import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/bookmark.dart';
import '../../../domain/entities/chapter_content.dart';
import '../../../domain/entities/download_task.dart';
import '../../../domain/repositories/library_repository.dart';
import '../../downloads/presentation/download_actions.dart';
import '../../downloads/presentation/download_providers.dart';
import 'novel_paginator.dart';
import 'novel_palette.dart';
import 'reader_providers.dart';
import 'reader_settings.dart';
import 'widgets/bookmarks_sheet.dart';
import 'widgets/chapter_sort_button.dart';
import 'widgets/reader_error.dart';
import 'widgets/reader_settings_sheet.dart';

/// A calm reader for text chapters.
///
/// Scroll and paged modes share the same themes, type controls, bookmarks,
/// progress saving, chapter navigation, and text-to-speech.
class NovelReaderScreen extends ConsumerStatefulWidget {
  const NovelReaderScreen({super.key, required this.session});

  final ReaderSession session;

  @override
  ConsumerState<NovelReaderScreen> createState() => _NovelReaderScreenState();
}

class _NovelReaderScreenState extends ConsumerState<NovelReaderScreen> {
  NovelContent? _content;
  List<String> _pages = const [''];
  Object? _error;
  bool _loading = true;
  bool _showChrome = true;
  bool _speaking = false;

  double _progress = 0;
  int _pageIndex = 0;
  Timer? _saveTimer;
  late final LibraryRepository _repository;
  late final _downloads = ref.read(downloadManagerProvider);
  late final TtsService _tts;

  @override
  void initState() {
    super.initState();
    _repository = ref.read(libraryRepositoryProvider);
    _tts = ref.read(ttsServiceProvider);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _load();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _persistProgress();
    unawaited(_tts.stop());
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
          .read(chapterMediaResolverProvider)
          .loadNovel(widget.session.chapter);
      if (!mounted) {
        return;
      }

      final pages = paginateNovelText(content.text);
      final resume = (widget.session.resumeProgress ?? 0).clamp(0.0, 1.0);
      setState(() {
        _content = content;
        _pages = pages;
        _progress = resume;
        _pageIndex = ((resume * pages.length).floor()).clamp(
          0,
          pages.length - 1,
        );
        _loading = false;
      });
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
          "Couldn't open this chapter. Check your connection and try again.",
        );
        _loading = false;
      });
    }
  }

  void _onProgress(double fraction) {
    if (!mounted) {
      return;
    }
    final next = fraction.clamp(0.0, 1.0);
    if ((next - _progress).abs() < 0.0005) {
      return;
    }
    setState(() => _progress = next);
    _scheduleSave();
  }

  void _onPageChanged(int page) {
    final total = math.max(1, _pages.length);
    setState(() {
      _pageIndex = page;
      _progress = ((page + 1) / total).clamp(0.0, 1.0);
    });
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 850), _persistProgress);
  }

  void _persistProgress() {
    final chapterId = widget.session.chapter.id;
    if (chapterId == null || _progress <= 0) {
      return;
    }
    unawaited(
      _repository.saveProgress(
        libraryId: widget.session.entry.id!,
        chapterId: chapterId,
        progress: _progress,
        completed: _progress >= 0.98,
      ),
    );
    if (_progress >= 0.98 && widget.session.chapter.isDownloaded) {
      unawaited(_downloads.autoDeleteIfFinished(chapterId));
    }
  }

  void _toggleChrome() {
    setState(() => _showChrome = !_showChrome);
  }

  void _cycleTheme() {
    final current = ref.read(readerSettingsProvider).novelTheme;
    final values = NovelTheme.values;
    final next = values[(values.indexOf(current) + 1) % values.length];
    ref.read(readerSettingsProvider.notifier).setNovelTheme(next);
  }

  void _adjustFontSize(double delta) {
    final controller = ref.read(readerSettingsProvider.notifier);
    final current = ref.read(readerSettingsProvider).novelFontSize;
    controller.setNovelFontSize(current + delta);
  }

  Future<void> _toggleSpeech() async {
    if (_speaking) {
      await _tts.stop();
      if (mounted) {
        setState(() => _speaking = false);
      }
      return;
    }

    final text = _content?.text.trim() ?? '';
    if (text.isEmpty) {
      _showMessage('There is no text to read aloud yet.');
      return;
    }

    setState(() => _speaking = true);
    try {
      await _tts.speak(text);
    } catch (_) {
      if (mounted) {
        _showMessage("Couldn't start text-to-speech on this device.");
      }
    } finally {
      if (mounted) {
        setState(() => _speaking = false);
      }
    }
  }

  String _previewText() {
    final content = _content;
    if (content == null) {
      return '';
    }

    if (ref.read(readerSettingsProvider).novelMode == NovelMode.paged) {
      final page = _pages[math.min(_pageIndex, _pages.length - 1)];
      return page.length <= 140 ? page : '${page.substring(0, 140)}…';
    }

    final text = content.text;
    if (text.isEmpty) {
      return '';
    }
    final center = (_progress * text.length).round().clamp(0, text.length - 1);
    final start = math.max(0, center - 50);
    final end = math.min(text.length, center + 110);
    return text.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  Bookmark? _bookmarkAtCurrentSpot(List<Bookmark> bookmarks) {
    final chapterId = widget.session.chapter.id;
    if (chapterId == null) {
      return null;
    }
    for (final bookmark in bookmarks) {
      if (bookmark.chapterId == chapterId &&
          (bookmark.progress - _progress).abs() < 0.03) {
        return bookmark;
      }
    }
    return null;
  }

  Future<void> _toggleBookmark(List<Bookmark> bookmarks) async {
    final chapterId = widget.session.chapter.id;
    if (chapterId == null) {
      return;
    }
    final existing = _bookmarkAtCurrentSpot(bookmarks);

    if (existing?.id != null) {
      await _repository.deleteBookmark(existing!.id!);
      ref.invalidate(bookmarksProvider(widget.session.entry.id!));
      _showMessage('Bookmark removed');
      return;
    }

    await _repository.addBookmark(
      BookmarkDraft(
        libraryId: widget.session.entry.id!,
        chapterId: chapterId,
        progress: _progress,
        preview: _previewText(),
      ),
    );
    ref.invalidate(bookmarksProvider(widget.session.entry.id!));
    _showMessage('Bookmark saved');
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
      _showMessage('This is the first chapter.');
      return;
    }
    context.replace('/read/$id');
  }

  void _openChapterList() {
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
                          '${widget.session.chapters.length} '
                          '${widget.session.chapters.length == 1 ? 'chapter' : 'chapters'}',
                          style: sheetContext.textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const ChapterSortButton(),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Expanded(
                      child: ListView.separated(
                        itemCount: indices.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (context, index) {
                          final chapter =
                              widget.session.chapters[indices[index]];
                          final current =
                              chapter.id == widget.session.chapter.id;
                          final read = chapter.readAt != null;
                          return Material(
                            key: ValueKey('reader-chapter-${chapter.id}'),
                            color: current
                                ? colors.surfaceRaised
                                : read
                                ? colors.surfaceMuted
                                : colors.surface,
                            borderRadius: AppRadii.cardRadius,
                            child: InkWell(
                              borderRadius: AppRadii.cardRadius,
                              onTap: () {
                                final id = chapter.id;
                                Navigator.of(context).pop();
                                if (id != null && !current) {
                                  context.replace('/read/$id');
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        chapter.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: sheetContext.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: current
                                                  ? colors.primary
                                                  : read
                                                  ? colors.textMuted
                                                  : colors.textPrimary,
                                              fontWeight: current
                                                  ? FontWeight.w700
                                                  : FontWeight.w400,
                                            ),
                                      ),
                                    ),
                                    if (current)
                                      Icon(
                                        AppIcons.play,
                                        size: 16,
                                        color: colors.primary,
                                      )
                                    else if (read)
                                      Icon(
                                        AppIcons.checkCircle,
                                        size: 16,
                                        color: colors.success,
                                      ),
                                  ],
                                ),
                              ),
                            ),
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

  void _openBookmarks() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return BookmarksSheet(
          session: widget.session,
          onOpenChapter: (chapterId) {
            if (chapterId != widget.session.chapter.id) {
              Navigator.of(sheetContext).pop();
              context.replace('/read/$chapterId');
            }
          },
        );
      },
    );
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const ReaderSettingsSheet(),
    );
  }

  Future<void> _downloadChapter() async {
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

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readerSettingsProvider);
    final palette = novelPalette(settings.novelTheme);
    final bookmarks =
        ref.watch(bookmarksProvider(widget.session.entry.id!)).asData?.value ??
        const <Bookmark>[];
    final downloads =
        ref.watch(downloadsProvider).asData?.value ?? const <DownloadTask>[];
    final download = downloadForChapter(downloads, widget.session.chapter.id);
    final currentBookmark = _bookmarkAtCurrentSpot(bookmarks);
    final content = _content;

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          if (content != null)
            Positioned.fill(
              child: AnimatedContainer(
                duration: context.reduceMotion
                    ? Duration.zero
                    : AppMotion.quick,
                color: palette.background,
                child: settings.novelMode == NovelMode.paged
                    ? _NovelPagedView(
                        key: ValueKey(
                          'novel-paged-${settings.novelTheme.name}-'
                          '${settings.direction.name}',
                        ),
                        pages: _pages,
                        initialProgress: _progress,
                        settings: settings,
                        palette: palette,
                        onPageChanged: _onPageChanged,
                        onToggleChrome: _toggleChrome,
                        onPreviousChapter: _goPreviousChapter,
                        onNextChapter: _goNextChapter,
                        hasPrevious: widget.session.previousChapter != null,
                        hasNext: widget.session.nextChapter != null,
                      )
                    : _NovelScrollView(
                        key: ValueKey('novel-scroll-${content.text.length}'),
                        text: content.text,
                        initialProgress: _progress,
                        settings: settings,
                        palette: palette,
                        onProgress: _onProgress,
                        onToggleChrome: _toggleChrome,
                        footer: _NovelFooter(
                          isLast: widget.session.nextChapter == null,
                          hasPrevious: widget.session.previousChapter != null,
                          onPrevious: _goPreviousChapter,
                          onNext: _goNextChapter,
                        ),
                      ),
              ),
            ),
          if (_loading)
            Positioned.fill(
              child: ColoredBox(
                color: palette.background,
                child: const _NovelLoading(),
              ),
            ),
          if (!_loading && _error != null)
            Positioned.fill(
              child: ReaderErrorScreen(
                message: _error is ChapterContentException
                    ? (_error! as ChapterContentException).message
                    : "Couldn't open this chapter. Check your connection.",
                onRetry: _load,
                onBack: () => context.pop(),
                sourceUrl: Uri.tryParse(widget.session.chapter.url ?? ''),
              ),
            ),
          if (content != null) ...[
            Positioned(
              top: MediaQuery.paddingOf(context).top,
              left: 0,
              right: 0,
              child: SizedBox(
                height: 3,
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  color: context.colors.primary,
                ),
              ),
            ),
            _buildTopBar(settings, palette, currentBookmark != null, bookmarks),
            if (_showChrome)
              _buildToolbar(settings, palette, content, bookmarks, download),
            if (_speaking)
              Positioned(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                bottom:
                    (_showChrome ? 78 : 18) +
                    MediaQuery.paddingOf(context).bottom,
                child: IgnorePointer(
                  child: Center(
                    child: Material(
                      color: palette.surface,
                      borderRadius: AppRadii.pillRadius,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              AppIcons.speakerHigh,
                              size: 16,
                              color: context.colors.primary,
                            ),
                            const SizedBox(width: AppSpacing.xxs),
                            Text(
                              'Reading aloud',
                              style: context.textTheme.labelMedium?.copyWith(
                                color: palette.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopBar(
    ReaderSettings settings,
    NovelPalette palette,
    bool bookmarked,
    List<Bookmark> bookmarks,
  ) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedSlide(
        duration: context.reduceMotion ? Duration.zero : AppMotion.standard,
        curve: AppMotion.softCurve,
        offset: _showChrome ? Offset.zero : const Offset(0, -1.4),
        child: AnimatedOpacity(
          duration: context.reduceMotion ? Duration.zero : AppMotion.quick,
          opacity: _showChrome ? 1 : 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xs,
              MediaQuery.paddingOf(context).top + AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.md,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  palette.background.withValues(alpha: 0.96),
                  palette.background.withValues(alpha: 0),
                ],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back to library',
                  color: palette.text,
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
                          color: palette.muted,
                        ),
                      ),
                      Text(
                        widget.session.chapter.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleMedium?.copyWith(
                          color: palette.text,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: bookmarked
                      ? 'Remove bookmark'
                      : 'Bookmark this spot',
                  color: bookmarked ? context.colors.primary : palette.text,
                  onPressed: () => _toggleBookmark(bookmarks),
                  icon: Icon(
                    bookmarked ? AppIcons.bookmarks : AppIcons.bookmarkSimple,
                  ),
                ),
                IconButton(
                  tooltip: 'Bookmark list',
                  color: palette.text,
                  onPressed: _openBookmarks,
                  icon: const Icon(AppIcons.listDashes),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar(
    ReaderSettings settings,
    NovelPalette palette,
    NovelContent content,
    List<Bookmark> bookmarks,
    DownloadTask? download,
  ) {
    return Positioned(
      left: AppSpacing.sm,
      right: AppSpacing.sm,
      bottom: AppSpacing.md + MediaQuery.paddingOf(context).bottom,
      child: AnimatedSlide(
        duration: context.reduceMotion ? Duration.zero : AppMotion.standard,
        curve: AppMotion.softCurve,
        offset: _showChrome ? Offset.zero : const Offset(0, 1.4),
        child: Center(
          child: Material(
            color: palette.surface,
            borderRadius: AppRadii.pillRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxs,
                vertical: AppSpacing.xxs,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _toolButton(
                      tooltip: 'Chapter list',
                      icon: AppIcons.listDashes,
                      palette: palette,
                      onPressed: _openChapterList,
                    ),
                    _toolButton(
                      tooltip: 'Smaller text',
                      icon: AppIcons.textT,
                      palette: palette,
                      onPressed: () => _adjustFontSize(-1),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.primary,
                        borderRadius: AppRadii.pillRadius,
                      ),
                      child: Text(
                        _pageLabel(settings),
                        style: context.textTheme.labelMedium?.copyWith(
                          color: context.colors.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _toolButton(
                      tooltip: 'Larger text',
                      icon: AppIcons.plus,
                      palette: palette,
                      onPressed: () => _adjustFontSize(1),
                    ),
                    _toolButton(
                      tooltip: 'Theme: ${settings.novelTheme.label}',
                      icon: AppIcons.palette,
                      palette: palette,
                      onPressed: _cycleTheme,
                    ),
                    _toolButton(
                      tooltip: _speaking ? 'Stop reading aloud' : 'Read aloud',
                      icon: _speaking ? AppIcons.pause : AppIcons.speakerHigh,
                      palette: palette,
                      onPressed: _toggleSpeech,
                    ),
                    _toolButton(
                      tooltip: _downloadTooltip(download),
                      icon: (download?.isComplete ?? false)
                          ? AppIcons.checkCircle
                          : AppIcons.download,
                      palette: palette,
                      onPressed: (download?.isComplete ?? false)
                          ? () => _showMessage(
                              'This chapter is saved for offline reading.',
                            )
                          : _downloadChapter,
                    ),
                    _toolButton(
                      tooltip: 'Reader settings',
                      icon: AppIcons.slidersHorizontal,
                      palette: palette,
                      onPressed: _openSettings,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolButton({
    required String tooltip,
    required IconData icon,
    required NovelPalette palette,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      padding: EdgeInsets.zero,
      color: palette.text,
      onPressed: onPressed,
      icon: Icon(icon, size: 19),
    );
  }

  String _downloadTooltip(DownloadTask? download) {
    return switch (download?.status) {
      null => 'Download chapter',
      DownloadStatus.queued => 'Waiting to download',
      DownloadStatus.downloading => 'Downloading…',
      DownloadStatus.paused => 'Resume download',
      DownloadStatus.completed => 'Saved offline',
      DownloadStatus.failed => 'Retry download',
    };
  }

  String _pageLabel(ReaderSettings settings) {
    if (settings.novelMode == NovelMode.scroll) {
      return '${(_progress * 100).round()}%';
    }
    return '${_pageIndex + 1} / ${_pages.length}';
  }
}

class _NovelScrollView extends StatefulWidget {
  const _NovelScrollView({
    super.key,
    required this.text,
    required this.initialProgress,
    required this.settings,
    required this.palette,
    required this.onProgress,
    required this.onToggleChrome,
    required this.footer,
  });

  final String text;
  final double initialProgress;
  final ReaderSettings settings;
  final NovelPalette palette;
  final ValueChanged<double> onProgress;
  final VoidCallback onToggleChrome;
  final Widget footer;

  @override
  State<_NovelScrollView> createState() => _NovelScrollViewState();
}

class _NovelScrollViewState extends State<_NovelScrollView> {
  final ScrollController _scroll = ScrollController();
  double _lastFraction = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_report);
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyResume());
  }

  @override
  void dispose() {
    _scroll.removeListener(_report);
    _scroll.dispose();
    super.dispose();
  }

  void _applyResume() {
    if (!mounted || !_scroll.hasClients) {
      return;
    }
    final fraction = widget.initialProgress.clamp(0.0, 1.0);
    if (fraction <= 0) {
      return;
    }
    final max = _scroll.position.maxScrollExtent;
    if (max > 0) {
      _scroll.jumpTo(max * fraction);
      _lastFraction = fraction;
    }
  }

  void _report() {
    if (!_scroll.hasClients) {
      return;
    }
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) {
      return;
    }
    final fraction = (_scroll.position.pixels / max).clamp(0.0, 1.0);
    if ((fraction - _lastFraction).abs() < 0.0005) {
      return;
    }
    _lastFraction = fraction;
    widget.onProgress(fraction);
  }

  void _handleTap(TapUpDetails details, double width) {
    final zone = details.localPosition.dx / width;
    if (zone >= 0.3 && zone <= 0.7) {
      widget.onToggleChrome();
      return;
    }
    if (!_scroll.hasClients) {
      return;
    }
    final direction = zone < 0.3 ? -1 : 1;
    final target =
        _scroll.position.pixels +
        direction * _scroll.position.viewportDimension * 0.8;
    final offset = target
        .clamp(0.0, _scroll.position.maxScrollExtent)
        .toDouble();
    if (context.reduceMotion) {
      _scroll.jumpTo(offset);
    } else {
      _scroll.animateTo(
        offset,
        duration: AppMotion.gentle,
        curve: AppMotion.softCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final palette = widget.palette;
    final bodyStyle = TextStyle(
      fontFamily: settings.novelFontFamily,
      fontSize: settings.novelFontSize,
      height: settings.novelLineHeight,
      color: palette.text,
      letterSpacing: settings.isSerif ? 0.1 : 0.05,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) => _handleTap(details, constraints.maxWidth),
          child: SingleChildScrollView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              settings.novelMargin,
              MediaQuery.paddingOf(context).top + AppSpacing.xxl,
              settings.novelMargin,
              AppSpacing.huge * 2,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SelectableText(widget.text, style: bodyStyle),
                    const SizedBox(height: AppSpacing.xl),
                    widget.footer,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NovelPagedView extends StatefulWidget {
  const _NovelPagedView({
    super.key,
    required this.pages,
    required this.initialProgress,
    required this.settings,
    required this.palette,
    required this.onPageChanged,
    required this.onToggleChrome,
    required this.onPreviousChapter,
    required this.onNextChapter,
    required this.hasPrevious,
    required this.hasNext,
  });

  final List<String> pages;
  final double initialProgress;
  final ReaderSettings settings;
  final NovelPalette palette;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onToggleChrome;
  final VoidCallback onPreviousChapter;
  final VoidCallback onNextChapter;
  final bool hasPrevious;
  final bool hasNext;

  @override
  State<_NovelPagedView> createState() => _NovelPagedViewState();
}

class _NovelPagedViewState extends State<_NovelPagedView> {
  late final PageController _controller;
  late int _page;

  @override
  void initState() {
    super.initState();
    final total = math.max(1, widget.pages.length);
    _page = (widget.initialProgress * total).floor().clamp(0, total - 1);
    _controller = PageController(initialPage: _page);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap(TapUpDetails details, double width) {
    final zone = details.localPosition.dx / width;
    if (zone >= 0.3 && zone <= 0.7) {
      widget.onToggleChrome();
      return;
    }
    final forward = zone > 0.7;
    if (forward) {
      if (_page >= widget.pages.length - 1) {
        if (widget.hasNext) {
          widget.onNextChapter();
        }
        return;
      }
      _controller.nextPage(
        duration: context.reduceMotion ? Duration.zero : AppMotion.gentle,
        curve: AppMotion.softCurve,
      );
    } else {
      if (_page <= 0) {
        if (widget.hasPrevious) {
          widget.onPreviousChapter();
        }
        return;
      }
      _controller.previousPage(
        duration: context.reduceMotion ? Duration.zero : AppMotion.gentle,
        curve: AppMotion.softCurve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final palette = widget.palette;
    final style = TextStyle(
      fontFamily: settings.novelFontFamily,
      fontSize: settings.novelFontSize,
      height: settings.novelLineHeight,
      color: palette.text,
      letterSpacing: settings.isSerif ? 0.1 : 0.05,
    );
    final isLast = _page >= widget.pages.length - 1;

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTapUp: (details) => _handleTap(details, constraints.maxWidth),
          child: Stack(
            children: [
              PageView.builder(
                controller: _controller,
                reverse: settings.direction == ReadingDirection.rightToLeft,
                itemCount: widget.pages.length,
                onPageChanged: (page) {
                  setState(() => _page = page);
                  widget.onPageChanged(page);
                },
                itemBuilder: (context, index) {
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      settings.novelMargin,
                      MediaQuery.paddingOf(context).top + AppSpacing.xxl,
                      settings.novelMargin,
                      AppSpacing.huge * 2,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 720),
                        child: SelectableText(
                          widget.pages[index],
                          style: style,
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (isLast)
                Positioned(
                  left: settings.novelMargin,
                  right: settings.novelMargin,
                  bottom:
                      AppSpacing.huge + MediaQuery.paddingOf(context).bottom,
                  child: Material(
                    color: palette.surface,
                    borderRadius: AppRadii.cardRadius,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: _NovelFooter(
                        isLast: !widget.hasNext,
                        hasPrevious: widget.hasPrevious,
                        onPrevious: widget.onPreviousChapter,
                        onNext: widget.onNextChapter,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NovelFooter extends StatelessWidget {
  const _NovelFooter({
    required this.isLast,
    required this.hasPrevious,
    required this.onPrevious,
    required this.onNext,
  });

  final bool isLast;
  final bool hasPrevious;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isLast ? AppIcons.checkCircle : AppIcons.bookOpen,
          size: 26,
          color: isLast ? colors.success : colors.primary,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          isLast ? "You're all caught up" : 'End of chapter',
          style: context.textTheme.titleSmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            if (hasPrevious)
              OutlinedButton.icon(
                onPressed: onPrevious,
                icon: const Icon(AppIcons.caretLeft, size: 16),
                label: const Text('Previous'),
              ),
            if (!isLast)
              FilledButton.icon(
                onPressed: onNext,
                icon: const Icon(AppIcons.caretRight, size: 16),
                label: const Text('Next chapter'),
              ),
          ],
        ),
      ],
    );
  }
}

class _NovelLoading extends StatelessWidget {
  const _NovelLoading();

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
            'Opening your chapter…',
            style: context.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
