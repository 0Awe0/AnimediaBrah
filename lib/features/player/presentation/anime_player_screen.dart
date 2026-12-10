import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../app/providers.dart';
import '../../../core/services/playback_controller.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../data/playback/media_kit_playback_controller.dart';
import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/chapter_content.dart';
import '../../reader/presentation/reader_providers.dart';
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
  StreamSubscription<PlaybackSnapshot>? _states;
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();

  VideoContent? _content;
  Object? _error;
  bool _loading = true;
  bool _showChrome = true;

  Timer? _hideTimer;
  Timer? _overlayTimer;
  String? _gestureLabel;
  double _brightness = 1;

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
    _states = _playback.states.listen(_onPlaybackState);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _load();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _overlayTimer?.cancel();
    unawaited(_states?.cancel());
    if (_ownsPlayback) {
      unawaited(_playback.dispose());
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final content = await ref
          .read(chapterContentServiceProvider)
          .loadVideo(widget.session.chapter);
      await _playback.open(content.url);
      await _playback.pause();
      if (!mounted) {
        return;
      }
      setState(() {
        _content = content;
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
    if (state.playing && _showChrome) {
      _scheduleHide();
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
      builder: (sheetContext) {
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
                  style: context.textTheme.titleLarge,
                ),
                Text(
                  '${widget.session.chapters.length} episodes',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Expanded(
                  child: ListView.separated(
                    itemCount: widget.session.chapters.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final chapter = widget.session.chapters[index];
                      final current = chapter.id == widget.session.chapter.id;
                      return _EpisodeRow(
                        chapter: chapter,
                        number: index + 1,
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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

  @override
  Widget build(BuildContext context) {
    final content = _content;

    if (_error != null) {
      return ReaderErrorScreen(
        title: "Couldn't open that episode",
        message: _error is ChapterContentException
            ? (_error! as ChapterContentException).message
            : "Couldn't open this episode. Check your connection.",
        onRetry: _load,
        onBack: () => context.pop(),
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
              Expanded(child: _buildUpNext()),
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
        if (!_snapshot.playing && !_snapshot.buffering)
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
                    PopupMenuButton<String>(
                      tooltip: 'More',
                      icon: const Icon(AppIcons.dotsThree, color: Colors.white),
                      onSelected: (value) {
                        if (value == 'episodes') {
                          _openEpisodes();
                        } else if (value == 'speed') {
                          _openSpeedSheet();
                        } else if (value == 'quality') {
                          _showMessage(
                            'Quality switching arrives with subtitle support.',
                          );
                        } else if (value == 'subtitles') {
                          _showMessage('Subtitles arrive in the next step.');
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
                    AppSpacing.xl,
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
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          activeTrackColor: colors.primary,
                          inactiveTrackColor: Colors.white24,
                          thumbColor: Colors.white,
                          overlayColor: colors.primary.withValues(alpha: 0.18),
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12,
                          ),
                        ),
                        child: Slider(
                          value: displayPosition.inMilliseconds
                              .toDouble()
                              .clamp(0, sliderMax),
                          max: sliderMax,
                          onChangeStart: _onScrubStart,
                          onChanged: _onScrubChanged,
                          onChangeEnd: _onScrubEnd,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        child: Row(
                          children: [
                            Text(
                              formatPlaybackTime(displayPosition),
                              style: context.textTheme.labelSmall?.copyWith(
                                color: Colors.white70,
                              ),
                            ),
                            const Spacer(),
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
                      ),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => _seekBy(-10),
                            child: const Text('−10s'),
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
                            child: const Text('+10s'),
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

  Widget _buildUpNext() {
    final colors = context.colors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      children: [
        Row(
          children: [
            Text('Up next', style: context.textTheme.titleMedium),
            const Spacer(),
            Text(
              '${widget.session.chapters.length} episodes',
              style: context.textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        for (var index = 0; index < widget.session.chapters.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _EpisodeRow(
              chapter: widget.session.chapters[index],
              number: index + 1,
              current: index == widget.session.chapterIndex,
              onTap: () {
                final id = widget.session.chapters[index].id;
                if (id != null && index != widget.session.chapterIndex) {
                  context.replace('/read/$id');
                }
              },
            ),
          ),
      ],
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

    return Material(
      color: current ? colors.surfaceRaised : colors.surface,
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
                  current ? AppIcons.playCircle : AppIcons.play,
                  color: current ? colors.primary : colors.textSecondary,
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
                        color: current ? colors.primary : colors.textPrimary,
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
                        color: colors.textSecondary,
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
