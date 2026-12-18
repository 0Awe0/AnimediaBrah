import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../app/providers.dart';
import '../../../core/services/cast_service.dart';
import '../../../core/services/pip_service.dart';
import '../../../core/services/playback_controller.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../data/playback/media_kit_playback_controller.dart';
import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/chapter_content.dart';
import '../../../domain/repositories/library_repository.dart';
import '../../browser/presentation/browser_providers.dart';
import '../../downloads/presentation/download_actions.dart';
import '../../downloads/presentation/download_providers.dart';
import '../../reader/presentation/reader_providers.dart';
import '../../reader/presentation/reader_settings.dart';
import '../../reader/presentation/widgets/chapter_sort_button.dart';
import '../../reader/presentation/widgets/reader_error.dart';

/// Full-screen anime player with HLS/MP4 playback and gesture controls.
class AnimePlayerScreen extends ConsumerStatefulWidget {
  const AnimePlayerScreen({
    super.key,
    required this.session,
    this.playback,
    this.videoSurface,
  });

  final ReaderSession session;

  /// Test seam. Production builds create a media_kit controller.
  final PlaybackController? playback;

  /// Test seam for the native video surface.
  final Widget? videoSurface;

  @override
  ConsumerState<AnimePlayerScreen> createState() => _AnimePlayerScreenState();
}

enum _DragKind { none, seek, brightness, volume }

class _AnimePlayerScreenState extends ConsumerState<AnimePlayerScreen> {
  late final PlaybackController _playback;
  late final bool _ownsPlayback;
  late final _downloads = ref.read(downloadManagerProvider);
  StreamSubscription<PlaybackSnapshot>? _states;
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();

  VideoContent? _content;
  Object? _error;
  bool _loading = true;
  bool _showChrome = true;
  bool _openingInBrave = false;

  Timer? _hideTimer;
  Timer? _overlayTimer;
  Timer? _saveTimer;
  Timer? _nextTimer;
  String? _gestureLabel;
  double _brightness = 1;

  String _qualityLabel = 'Auto';
  Uri? _subtitleUrl;
  String? _subtitleLabel;
  int? _nextCountdown;
  bool _completedHandled = false;
  bool _resumeApplied = false;
  bool _pipAvailable = false;
  late final LibraryRepository _repository;
  late final PipService _pip;
  late final CastService _cast;

  double? _scrubValue;
  Duration? _seekPreview;
  _DragKind _dragKind = _DragKind.none;
  Duration _dragStartPosition = Duration.zero;
  double _dragStartValue = 0;
  double _dragPixels = 0;
  double _videoWidth = 1;
  Offset? _doubleTapLocal;

  @override
  void initState() {
    super.initState();
    _ownsPlayback = widget.playback == null;
    _playback = widget.playback ?? MediaKitPlaybackController();
    _snapshot = _playback.snapshot;
    _repository = ref.read(libraryRepositoryProvider);
    _pip = ref.read(pipServiceProvider);
    _cast = ref.read(castServiceProvider);
    _states = _playback.states.listen(_onPlaybackState);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _saveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _persistProgress();
    });
    _checkPip();
    _load();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _overlayTimer?.cancel();
    _saveTimer?.cancel();
    _nextTimer?.cancel();
    _persistProgress();
    unawaited(_states?.cancel());
    if (_ownsPlayback) {
      unawaited(_playback.dispose());
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _checkPip() async {
    final available = await _pip.isAvailable();
    if (mounted && available) {
      setState(() => _pipAvailable = true);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final content = await ref
          .read(chapterMediaResolverProvider)
          .loadVideo(widget.session.chapter);
      await _playback.open(content.url);
      await _playback.pause();
      final subtitle = _subtitleUrl;
      if (subtitle != null) {
        await _playback.setSubtitle(subtitle);
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _content = content;
        _qualityLabel = 'Auto';
        _loading = false;
      });
      _scheduleHide();
    } on ChapterContentException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = const ChapterContentException(
          "Couldn't open this episode. Check your connection and try again.",
        );
        _loading = false;
      });
    }
  }

  void _onPlaybackState(PlaybackSnapshot state) {
    if (!mounted) {
      return;
    }
    setState(() => _snapshot = state);
    _applyResume(state);
    if (state.completed) {
      _handleCompleted();
    } else if (state.hasDuration &&
        state.position < state.duration - const Duration(seconds: 2)) {
      _completedHandled = false;
    }
    if (state.playing && _showChrome) {
      _scheduleHide();
    }
  }

  void _applyResume(PlaybackSnapshot state) {
    if (_resumeApplied || !state.hasDuration) {
      return;
    }
    final fraction = (widget.session.resumeProgress ?? 0).clamp(0.0, 1.0);
    if (fraction <= 0.01) {
      _resumeApplied = true;
      return;
    }
    _resumeApplied = true;
    final target = Duration(
      milliseconds: (state.duration.inMilliseconds * fraction).round(),
    );
    unawaited(_playback.seek(target));
    _showGesture('Resumed at ${formatPlaybackTime(target)}');
  }

  void _handleCompleted() {
    if (_completedHandled) {
      return;
    }
    _completedHandled = true;
    _persistProgress(forceCompleted: true);
    final next = widget.session.nextChapter;
    if (next?.id == null) {
      return;
    }
    setState(() => _nextCountdown = 5);
    _nextTimer?.cancel();
    _nextTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final remaining = (_nextCountdown ?? 1) - 1;
      if (remaining <= 0) {
        timer.cancel();
        setState(() => _nextCountdown = null);
        context.replace('/read/${next!.id}');
        return;
      }
      setState(() => _nextCountdown = remaining);
    });
  }

  void _cancelAutoNext() {
    _nextTimer?.cancel();
    setState(() {
      _nextCountdown = null;
      _completedHandled = true;
    });
  }

  void _persistProgress({bool forceCompleted = false}) {
    final libraryId = widget.session.entry.id;
    final chapterId = widget.session.chapter.id;
    if (libraryId == null || chapterId == null) {
      return;
    }
    final snapshot = _snapshot;
    if (!snapshot.hasDuration) {
      return;
    }
    final fraction = snapshot.progress;
    if (fraction <= 0 && !forceCompleted) {
      return;
    }
    unawaited(
      _saveProgress(
        libraryId: libraryId,
        chapterId: chapterId,
        progress: forceCompleted ? 1 : fraction,
        completed: forceCompleted || fraction >= 0.98,
      ),
    );
  }

  Future<void> _saveProgress({
    required int libraryId,
    required int chapterId,
    required double progress,
    required bool completed,
  }) async {
    try {
      await _repository.saveProgress(
        libraryId: libraryId,
        chapterId: chapterId,
        progress: progress,
        completed: completed,
      );
      if (completed && widget.session.chapter.isDownloaded) {
        unawaited(_downloads.autoDeleteIfFinished(chapterId));
      }
    } catch (_) {
      // The database can be gone when the player is torn down mid-save.
    }
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (!_snapshot.playing) {
      return;
    }
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _showChrome = false);
      }
    });
  }

  void _toggleChrome() {
    setState(() => _showChrome = !_showChrome);
    if (_showChrome) {
      _scheduleHide();
    } else {
      _hideTimer?.cancel();
    }
  }

  Future<void> _togglePlay() async {
    if (_snapshot.playing) {
      await _playback.pause();
      _persistProgress();
    } else {
      if (_snapshot.completed && _snapshot.hasDuration) {
        await _playback.seek(Duration.zero);
      }
      await _playback.play();
    }
    if (mounted) {
      _scheduleHide();
    }
  }

  Future<void> _seekBy(int seconds) async {
    final enabled = _snapshot.hasDuration;
    final target = enabled
        ? _snapshot.position + Duration(seconds: seconds)
        : _snapshot.position;
    final clamped = enabled
        ? Duration(
            milliseconds: target.inMilliseconds.clamp(
              0,
              _snapshot.duration.inMilliseconds,
            ),
          )
        : target;
    await _playback.seek(clamped);
    _showGesture(seconds < 0 ? '−${seconds.abs()}s' : '+$seconds s');
  }

  void _showGesture(String label) {
    _overlayTimer?.cancel();
    setState(() => _gestureLabel = label);
    _overlayTimer = Timer(const Duration(milliseconds: 850), () {
      if (mounted) {
        setState(() {
          _gestureLabel = null;
          _seekPreview = null;
        });
      }
    });
  }

  void _onTap() => _toggleChrome();

  void _onDoubleTapDown(TapDownDetails details) {
    _doubleTapLocal = details.localPosition;
  }

  Future<void> _onDoubleTap() async {
    final width = _videoWidth <= 1 ? 1 : _videoWidth;
    final x = _doubleTapLocal?.dx ?? width / 2;
    final forward = x >= width / 2;
    await _seekBy(forward ? 10 : -10);
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _dragKind = _DragKind.seek;
    _dragStartPosition = _snapshot.position;
    _dragPixels = 0;
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (_dragKind != _DragKind.seek || !_snapshot.hasDuration) {
      return;
    }
    _dragPixels += details.delta.dx;
    final span = _snapshot.duration.inMilliseconds;
    final delta = (_dragPixels / math.max(_videoWidth, 1) * span * 0.55);
    final preview = Duration(
      milliseconds: (_dragStartPosition.inMilliseconds + delta).round().clamp(
        0,
        span,
      ),
    );
    setState(() {
      _seekPreview = preview;
      _gestureLabel =
          '${formatPlaybackTime(preview)} / '
          '${formatPlaybackTime(_snapshot.duration)}';
    });
  }

  Future<void> _onHorizontalDragEnd(DragEndDetails details) async {
    final preview = _seekPreview;
    _dragKind = _DragKind.none;
    if (preview != null) {
      await _playback.seek(preview);
      _showGesture('Seek ${formatPlaybackTime(preview)}');
    }
    setState(() => _seekPreview = null);
  }

  void _onVerticalDragStart(DragStartDetails details) {
    final left = details.localPosition.dx < _videoWidth / 2;
    _dragKind = left ? _DragKind.brightness : _DragKind.volume;
    _dragStartValue = left ? _brightness : _snapshot.volume;
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    final height = MediaQuery.sizeOf(context).height;
    final delta = -details.delta.dy / math.max(height, 1) * 1.6;
    final next = (_dragStartValue + delta).clamp(0.0, 1.0);

    if (_dragKind == _DragKind.brightness) {
      setState(() => _brightness = next.clamp(0.2, 1.0));
      _showGesture('Brightness ${(_brightness * 100).round()}%');
    } else if (_dragKind == _DragKind.volume) {
      unawaited(_playback.setVolume(next));
      _showGesture('Volume ${(next * 100).round()}%');
    }
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    _dragKind = _DragKind.none;
  }

  void _onScrubStart(double value) {
    setState(() => _scrubValue = value);
  }

  void _onScrubChanged(double value) {
    setState(() => _scrubValue = value);
  }

  Future<void> _onScrubEnd(double value) async {
    await _playback.seek(Duration(milliseconds: value.round()));
    if (mounted) {
      setState(() => _scrubValue = null);
      _scheduleHide();
    }
  }

  void _openEpisodes() {
    final colors = context.colors;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) {
        return Consumer(
          builder: (sheetContext, ref, _) {
            final order = ref.watch(
              readerSettingsProvider.select(
                (settings) => settings.chapterOrder,
              ),
            );
            final indices = order.displayIndices(
              widget.session.chapters.length,
            );
            return FractionallySizedBox(
              heightFactor: 0.72,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.outline,
                          borderRadius: AppRadii.pillRadius,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      widget.session.entry.title,
                      style: sheetContext.textTheme.titleLarge,
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${widget.session.chapters.length} episodes',
                          style: sheetContext.textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const ChapterSortButton(tooltip: 'Sort episodes'),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Expanded(
                      child: ListView.separated(
                        itemCount: indices.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, index) {
                          final chapterIndex = indices[index];
                          final chapter = widget.session.chapters[chapterIndex];
                          final current =
                              chapterIndex == widget.session.chapterIndex;
                          return _EpisodeRow(
                            chapter: chapter,
                            number: chapterIndex + 1,
                            current: current,
                            onTap: () {
                              final id = chapter.id;
                              Navigator.of(context).pop();
                              if (id != null && !current) {
                                context.replace('/read/$id');
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openSpeedSheet() {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Playback speed', style: context.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final speed in speeds)
                      ChoiceChip(
                        label: Text('${_speedLabel(speed)}×'),
                        selected: (_snapshot.rate - speed).abs() < 0.01,
                        onSelected: (_) {
                          _playback.setRate(speed);
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openQualitySheet() {
    final content = _content;
    if (content == null) {
      return;
    }
    final options = <String, Uri>{'Auto': content.url, ...content.variants};

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Quality', style: context.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                for (final entry in options.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.key),
                    trailing: _qualityLabel == entry.key
                        ? Icon(AppIcons.check, color: context.colors.primary)
                        : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      if (_qualityLabel != entry.key) {
                        unawaited(_selectQuality(entry.key, entry.value));
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectQuality(String label, Uri url) async {
    final wasPlaying = _snapshot.playing;
    final position = _snapshot.position;
    setState(() => _qualityLabel = label);

    try {
      await _playback.open(url, startAt: position);
      final subtitle = _subtitleUrl;
      if (subtitle != null) {
        await _playback.setSubtitle(subtitle);
      }
      if (wasPlaying) {
        await _playback.play();
      }
      if (mounted) {
        _showMessage('Streaming in $label');
      }
    } catch (_) {
      if (mounted) {
        _showMessage("Couldn't switch quality. Try another stream.");
      }
    }
  }

  void _openSubtitleSheet() {
    final content = _content;
    if (content == null) {
      return;
    }
    final options = <String, Uri?>{
      'Off': null,
      for (var i = 0; i < content.subtitleUrls.length; i++)
        'Subtitle ${i + 1}': content.subtitleUrls[i],
    };

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Subtitles', style: context.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                if (content.subtitleUrls.isEmpty)
                  Text(
                    'This episode has no subtitle tracks.',
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                for (final entry in options.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.key),
                    trailing:
                        _subtitleLabel ==
                            (entry.value == null ? null : entry.key)
                        ? Icon(AppIcons.check, color: context.colors.primary)
                        : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(_selectSubtitle(entry.key, entry.value));
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _selectSubtitle(String label, Uri? url) async {
    setState(() {
      _subtitleUrl = url;
      _subtitleLabel = url == null ? null : label;
    });
    await _playback.setSubtitle(url);
    if (mounted) {
      _showMessage(url == null ? 'Subtitles off' : '$label on');
    }
  }

  Future<void> _enterPip() async {
    final entered = await _pip.enter();
    if (entered || !mounted) {
      return;
    }
    _showMessage('Picture in picture is not available right now.');
  }

  Future<void> _openCastSheet() async {
    final content = _content;
    if (content == null) {
      return;
    }
    await _cast.startDiscovery();
    if (!mounted) {
      return;
    }

    final selected = await showModalBottomSheet<CastDeviceInfo>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Cast to a device', style: context.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                StreamBuilder<List<CastDeviceInfo>>(
                  stream: _cast.devices,
                  builder: (context, snapshot) {
                    final devices = snapshot.data ?? const <CastDeviceInfo>[];
                    if (devices.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        child: Text(
                          'Looking for Cast devices on your Wi-Fi network…',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: context.colors.textSecondary,
                          ),
                        ),
                      );
                    }
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final device in devices)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              AppIcons.broadcast,
                              color: context.colors.primary,
                            ),
                            title: Text(device.name),
                            onTap: () => Navigator.of(sheetContext).pop(device),
                          ),
                      ],
                    );
                  },
                ),
                TextButton.icon(
                  onPressed: () async {
                    await _cast.stopCasting();
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                  },
                  icon: const Icon(AppIcons.close),
                  label: const Text('Stop casting'),
                ),
              ],
            ),
          ),
        );
      },
    );
    await _cast.stopDiscovery();
    if (selected == null || !mounted) {
      return;
    }

    try {
      await _cast.connect(selected);
      await _cast.cast(
        content.url,
        title: widget.session.entry.title,
        subtitle: widget.session.chapter.title,
        contentType: content.mimeType,
      );
      await _playback.pause();
      if (mounted) {
        _showMessage('Casting to ${selected.name}');
      }
    } catch (_) {
      if (mounted) {
        _showMessage("Couldn't reach ${selected.name}. Try again.");
      }
    }
  }

  void _showMessage(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _downloadEpisode() async {
    await enqueueChapterDownload(
      ref,
      entry: widget.session.entry,
      chapter: widget.session.chapter,
      onMessage: (message) {
        if (mounted) {
          _showMessage(message);
        }
      },
    );
  }

  void _goNextChapter() {
    final id = widget.session.nextChapter?.id;
    if (id == null) {
      _showMessage("You're all caught up with this story.");
      return;
    }
    context.replace('/read/$id');
  }

  void _goPreviousChapter() {
    final id = widget.session.previousChapter?.id;
    if (id == null) {
      _showMessage('This is the first episode.');
      return;
    }
    context.replace('/read/$id');
  }

  Future<void> _openInBrave(Uri sourceUrl) async {
    if (_openingInBrave) return;
    _openingInBrave = true;
    try {
      final opened = await ref.read(openBraveProvider)(sourceUrl);
      if (mounted && !opened) {
        _showMessage(
          'Could not open Brave.',
          action: SnackBarAction(
            label: 'Copy link',
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: sourceUrl.toString())),
          ),
        );
      }
    } finally {
      _openingInBrave = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    final chapterOrder = ref.watch(
      readerSettingsProvider.select((settings) => settings.chapterOrder),
    );

    if (_error != null) {
      return ReaderErrorScreen(
        title: "Couldn't open that episode",
        message: _error is ChapterContentException
            ? (_error! as ChapterContentException).message
            : "Couldn't open this episode. Check your connection.",
        onRetry: _load,
        onBack: () => context.pop(),
        sourceUrl: Uri.tryParse(widget.session.chapter.url?.trim() ?? ''),
        onOpenInBrave: _openInBrave,
      );
    }

    if (_loading || content == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF0C0913),
        body: _PlayerLoading(),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0C0913),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final landscape = constraints.maxWidth > constraints.maxHeight;
          if (landscape) {
            return _buildVideoArea(content, fill: true);
          }

          return Column(
            children: [
              _buildVideoArea(content),
              Expanded(child: _buildUpNext(chapterOrder)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildVideoArea(VideoContent content, {bool fill = false}) {
    final video = AspectRatio(
      aspectRatio: 16 / 10,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _videoWidth = constraints.maxWidth;
          return _buildVideoStack(content);
        },
      ),
    );

    if (fill) {
      return SizedBox.expand(
        child: LayoutBuilder(
          builder: (context, constraints) {
            _videoWidth = constraints.maxWidth;
            return _buildVideoStack(content);
          },
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.xs,
        ),
        child: ClipRRect(
          borderRadius: AppRadii.cardRadius,
          child: ColoredBox(color: Colors.black, child: video),
        ),
      ),
    );
  }

  Widget _buildVideoStack(VideoContent content) {
    final surface = _buildSurface();
    final colors = context.colors;
    final displayPosition = _scrubValue == null
        ? _snapshot.position
        : Duration(milliseconds: _scrubValue!.round());
    final sliderMax = math.max(
      1.0,
      _snapshot.duration.inMilliseconds.toDouble(),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _onTap,
          onDoubleTapDown: _onDoubleTapDown,
          onDoubleTap: _onDoubleTap,
          onHorizontalDragStart: _onHorizontalDragStart,
          onHorizontalDragUpdate: _onHorizontalDragUpdate,
          onHorizontalDragEnd: _onHorizontalDragEnd,
          onVerticalDragStart: _onVerticalDragStart,
          onVerticalDragUpdate: _onVerticalDragUpdate,
          onVerticalDragEnd: _onVerticalDragEnd,
          child: surface,
        ),
        if (_brightness < 1)
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 1 - _brightness),
              ),
            ),
          ),
        if (_snapshot.buffering)
          const Center(
            child: SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ),
        if (!_snapshot.playing &&
            !_snapshot.buffering &&
            _nextCountdown == null)
          Center(
            child: _PlayPauseButton(
              playing: false,
              large: true,
              onPressed: _togglePlay,
            ),
          ),
        if (_gestureLabel != null)
          Positioned(
            top: AppSpacing.lg,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: AppRadii.pillRadius,
                ),
                child: Text(
                  _gestureLabel!,
                  style: context.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: AnimatedOpacity(
            duration: context.reduceMotion ? Duration.zero : AppMotion.quick,
            opacity: _showChrome ? 1 : 0,
            child: IgnorePointer(
              ignoring: !_showChrome,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xxs,
                  MediaQuery.paddingOf(context).top + AppSpacing.xxs,
                  AppSpacing.xxs,
                  AppSpacing.xl,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.72),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      color: Colors.white,
                      onPressed: () => context.pop(),
                      icon: const Icon(AppIcons.arrowLeft),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.session.entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelMedium?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          Text(
                            '${widget.session.chapter.title}'
                            ' · episode ${widget.session.chapterIndex + 1}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_cast.isSupported)
                      IconButton(
                        tooltip: 'Cast',
                        color: Colors.white,
                        onPressed: _openCastSheet,
                        icon: const Icon(AppIcons.broadcast),
                      ),
                    if (_pipAvailable)
                      IconButton(
                        tooltip: 'Picture in picture',
                        color: Colors.white,
                        onPressed: _enterPip,
                        icon: const Icon(AppIcons.pictureInPicture),
                      ),
                    PopupMenuButton<String>(
                      tooltip: 'More',
                      icon: const Icon(AppIcons.dotsThree, color: Colors.white),
                      onSelected: (value) {
                        if (value == 'episodes') {
                          _openEpisodes();
                        } else if (value == 'speed') {
                          _openSpeedSheet();
                        } else if (value == 'quality') {
                          _openQualitySheet();
                        } else if (value == 'subtitles') {
                          _openSubtitleSheet();
                        } else if (value == 'download') {
                          _downloadEpisode();
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'episodes',
                          child: Text('Episodes'),
                        ),
                        PopupMenuItem(
                          value: 'speed',
                          child: Text('Playback speed'),
                        ),
                        PopupMenuItem(value: 'quality', child: Text('Quality')),
                        PopupMenuItem(
                          value: 'subtitles',
                          child: Text('Subtitles'),
                        ),
                        PopupMenuItem(
                          value: 'download',
                          child: Text('Save episode offline'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AnimatedSlide(
            duration: context.reduceMotion ? Duration.zero : AppMotion.standard,
            curve: AppMotion.softCurve,
            offset: _showChrome ? Offset.zero : const Offset(0, 1.05),
            child: AnimatedOpacity(
              duration: context.reduceMotion ? Duration.zero : AppMotion.quick,
              opacity: _showChrome ? 1 : 0,
              child: IgnorePointer(
                ignoring: !_showChrome,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.86),
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _PlayerChip(
                            icon: AppIcons.television,
                            label: _qualityLabel,
                            active: true,
                            onTap: _openQualitySheet,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _PlayerChip(
                            icon: AppIcons.clock,
                            label: '${_speedLabel(_snapshot.rate)}×',
                            active: (_snapshot.rate - 1).abs() > 0.01,
                            onTap: _openSpeedSheet,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _PlayerChip(
                            icon: AppIcons.subtitles,
                            label: _subtitleLabel ?? 'Off',
                            active: _subtitleLabel != null,
                            onTap: _openSubtitleSheet,
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Text(
                            formatPlaybackTime(displayPosition),
                            style: context.textTheme.labelSmall?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                activeTrackColor: colors.primary,
                                inactiveTrackColor: Colors.white24,
                                thumbColor: Colors.white,
                                overlayColor: colors.primary.withValues(
                                  alpha: 0.18,
                                ),
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 5,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 12,
                                ),
                              ),
                              child: Slider(
                                semanticFormatterCallback: (value) =>
                                    'Playback position ${formatPlaybackTime(Duration(milliseconds: value.round()))}',
                                value: displayPosition.inMilliseconds
                                    .toDouble()
                                    .clamp(0, sliderMax),
                                max: sliderMax,
                                onChangeStart: _onScrubStart,
                                onChanged: _onScrubChanged,
                                onChangeEnd: _onScrubEnd,
                              ),
                            ),
                          ),
                          Text(
                            _snapshot.hasDuration
                                ? formatPlaybackTime(_snapshot.duration)
                                : '--:--',
                            style: context.textTheme.labelSmall?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => _seekBy(-10),
                            child: const Text(
                              '−10s',
                              semanticsLabel: 'Back ten seconds',
                            ),
                          ),
                          IconButton(
                            tooltip: 'Previous episode',
                            color: Colors.white,
                            onPressed: _goPreviousChapter,
                            icon: const Icon(AppIcons.skipBack),
                          ),
                          const Spacer(),
                          _PlayPauseButton(
                            playing: _snapshot.playing,
                            onPressed: _togglePlay,
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Next episode',
                            color: Colors.white,
                            onPressed: _goNextChapter,
                            icon: const Icon(AppIcons.skipForward),
                          ),
                          TextButton(
                            onPressed: () => _seekBy(10),
                            child: const Text(
                              '+10s',
                              semanticsLabel: 'Forward ten seconds',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_nextCountdown != null)
          Positioned.fill(
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                margin: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.88),
                  borderRadius: AppRadii.cardRadius,
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Up next',
                      style: context.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      widget.session.nextChapter?.title ?? 'Next episode',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleSmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      'Playing in ${_nextCountdown}s',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    TextButton(
                      onPressed: _cancelAutoNext,
                      child: const Text('Stay here'),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSurface() {
    final injected = widget.videoSurface;
    if (injected != null) {
      return injected;
    }
    final playback = _playback;
    if (playback is MediaKitPlaybackController) {
      return Video(
        controller: playback.videoController,
        controls: NoVideoControls,
        fit: BoxFit.contain,
      );
    }
    return const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Icon(AppIcons.television, size: 56, color: Colors.white24),
      ),
    );
  }

  Widget _buildUpNext(ChapterOrder order) {
    final colors = context.colors;
    final indices = order.displayIndices(widget.session.chapters.length);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Up next', style: context.textTheme.titleMedium),
            const ChapterSortButton(tooltip: 'Sort episodes'),
            Text(
              '${widget.session.chapters.length} episodes',
              style: context.textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final chapterIndex in indices)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _EpisodeRow(
              chapter: widget.session.chapters[chapterIndex],
              number: chapterIndex + 1,
              current: chapterIndex == widget.session.chapterIndex,
              onTap: () {
                final id = widget.session.chapters[chapterIndex].id;
                if (id != null && chapterIndex != widget.session.chapterIndex) {
                  context.replace('/read/$id');
                }
              },
            ),
          ),
      ],
    );
  }
}

class _PlayerChip extends StatelessWidget {
  const _PlayerChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Material(
      color: active ? colors.secondary : Colors.white12,
      borderRadius: AppRadii.pillRadius,
      child: InkWell(
        borderRadius: AppRadii.pillRadius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 4,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: active ? Colors.black : Colors.white),
              const SizedBox(width: 4),
              Text(
                label,
                style: context.textTheme.labelSmall?.copyWith(
                  color: active ? Colors.black : Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  const _PlayPauseButton({
    required this.playing,
    required this.onPressed,
    this.large = false,
  });

  final bool playing;
  final VoidCallback onPressed;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final size = large ? 66.0 : 46.0;

    return Tooltip(
      message: playing ? 'Pause' : 'Play',
      child: Material(
        color: colors.primary,
        shape: const CircleBorder(),
        elevation: 4,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              playing ? AppIcons.pause : AppIcons.play,
              color: colors.onPrimary,
              size: large ? 32 : 24,
            ),
          ),
        ),
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({
    required this.chapter,
    required this.number,
    required this.current,
    required this.onTap,
  });

  final Chapter chapter;
  final int number;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final read = chapter.readAt != null;

    return Material(
      key: ValueKey('episode-row-${chapter.id}'),
      color: current
          ? colors.surfaceRaised
          : read
          ? colors.surfaceMuted
          : colors.surface,
      borderRadius: AppRadii.cardRadius,
      child: InkWell(
        borderRadius: AppRadii.cardRadius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: Row(
            children: [
              Container(
                width: 72,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: AppRadii.thumbRadius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colors.surfaceMuted,
                      colors.primary.withValues(alpha: 0.38),
                    ],
                  ),
                ),
                child: Icon(
                  current
                      ? AppIcons.playCircle
                      : read
                      ? AppIcons.checkCircle
                      : AppIcons.play,
                  color: current
                      ? colors.primary
                      : read
                      ? colors.success
                      : colors.textSecondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chapter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: current
                            ? colors.primary
                            : read
                            ? colors.textMuted
                            : colors.textPrimary,
                        fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    Text(
                      current
                          ? 'Now playing · episode $number'
                          : 'Episode $number',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelSmall?.copyWith(
                        color: read ? colors.textMuted : colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (current)
                Icon(AppIcons.speakerHigh, size: 18, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerLoading extends StatelessWidget {
  const _PlayerLoading();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppLogo(size: 64),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Warming up the episode…',
            style: context.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

String formatPlaybackTime(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$minutes:$seconds';
  }
  return '$minutes:$seconds';
}

String _speedLabel(double rate) {
  if ((rate - rate.roundToDouble()).abs() < 0.01) {
    return rate.round().toString();
  }
  return rate
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '');
}
