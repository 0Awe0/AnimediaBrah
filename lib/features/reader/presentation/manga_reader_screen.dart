import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/bookmark.dart';
import '../../../domain/entities/chapter_content.dart';
import '../../../domain/entities/content_type.dart';
import '../../../domain/entities/download_task.dart';
import '../../../domain/repositories/library_repository.dart';
import '../../downloads/presentation/download_actions.dart';
import '../../downloads/presentation/download_providers.dart';
import '../../player/presentation/anime_player_screen.dart';
import 'novel_reader_screen.dart';
import 'reader_providers.dart';
import 'reader_settings.dart';
import 'widgets/bookmarks_sheet.dart';
import 'widgets/chapter_sort_button.dart';
import 'widgets/reader_error.dart';
import 'widgets/reader_settings_sheet.dart';

/// Full-screen reader entry point. Loads the saved chapter and sends it to the
/// matching reader for its content type.
class ReaderLauncher extends ConsumerWidget {
  const ReaderLauncher({super.key, required this.chapterId});

  final int chapterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(readerSessionProvider(chapterId));

    return session.when(
      loading: () => const _ReaderLoading(),
      error: (error, stackTrace) => ReaderErrorScreen(
        message: error is ReaderSessionException
            ? error.message
            : "Couldn't open that chapter. Check your library and try again.",
        onRetry: () => ref.invalidate(readerSessionProvider(chapterId)),
      ),
      data: (session) {
        return switch (session.entry.type) {
          ContentType.manga => MangaReaderScreen(session: session),
          ContentType.novel => NovelReaderScreen(session: session),
          ContentType.anime => AnimePlayerScreen(session: session),
        };
      },
    );
  }
}

class _ReaderLoading extends StatelessWidget {
  const _ReaderLoading();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 64, pose: MascotPose.loading),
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
      ),
    );
  }
}

/// Builds one page image. Tests can swap this for a colored box.
typedef MangaPageBuilder = Widget Function(
  BuildContext context,
  Uri url,
  BoxFit fit,
);

/// The manga reader.
///
/// Supports vertical webtoon scrolling, single-page and double-page spreads,
/// left-to-right and right-to-left turns, pinch and double-tap zoom, and
/// progress saving.
class MangaReaderScreen extends ConsumerStatefulWidget {
  const MangaReaderScreen({super.key, required this.session, this.pageBuilder});

  final ReaderSession session;
  final MangaPageBuilder? pageBuilder;

  @override
  ConsumerState<MangaReaderScreen> createState() => _MangaReaderScreenState();
}

class _MangaReaderScreenState extends ConsumerState<MangaReaderScreen> {
  MangaContent? _content;
  Object? _error;
  bool _loading = true;
  bool _showChrome = true;

  int _currentIndex = 0;
  final _scrollProgress = ValueNotifier(0.0);
  double? _pendingResume;
  Timer? _saveTimer;
  bool _vertical = true;
  late final LibraryRepository _repository;
  late final _downloads = ref.read(downloadManagerProvider);

  @override
  void initState() {
    super.initState();
    _repository = ref.read(libraryRepositoryProvider);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _load();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _persistProgress();
    _scrollProgress.dispose();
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
          .loadManga(widget.session.chapter);
      if (!mounted) {
        return;
      }

      final resume = widget.session.resumeProgress;
      final start = resume == null || resume <= 0
          ? 0
          : (resume * content.pageCount).floor().clamp(
              0,
              content.pageCount - 1,
            );

      setState(() {
        _content = content;
        _currentIndex = start;
        _pendingResume = resume;
        _loading = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _precacheAround(content);
      });
      _applyVerticalResume();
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

  /// Vertical lists have no fixed page height, so wait for layout before
  /// jumping to the saved fraction.
  void _applyVerticalResume() {
    final resume = _pendingResume;
    if (resume == null || resume <= 0) {
      return;
    }
    _pendingResume = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final content = _content;
      if (content == null ||
          ref.read(readerSettingsProvider).mangaLayout !=
              MangaLayout.vertical) {
        return;
      }
      final state = _verticalKey.currentState;
      state?.jumpToFraction(resume);
    });
  }

  final GlobalKey<_VerticalMangaViewState> _verticalKey =
      GlobalKey<_VerticalMangaViewState>();

  void _precacheAround(MangaContent content) {
    if (widget.pageBuilder != null ||
        !mounted ||
        _vertical ||
        !ref.read(readerSettingsProvider).preloadPages) {
      return;
    }
    for (var offset = -1; offset <= 2; offset++) {
      final index = _currentIndex + offset;
      if (index < 0 || index >= content.pageCount) {
        continue;
      }
      precacheImage(
        _pageProvider(content.pages[index]),
        context,
        onError: (error, stackTrace) {},
      );
    }
  }

  void _onIndexChanged(int index) {
    final content = _content;
    if (content == null) {
      return;
    }
    final clamped = index.clamp(0, content.pageCount - 1);
    if (clamped != _currentIndex) {
      setState(() => _currentIndex = clamped);
    }
    _scheduleSave();
    _precacheAround(content);
  }

  void _onScrollFraction(double fraction) {
    if (!mounted) {
      return;
    }
    final content = _content;
    if (content == null) {
      return;
    }
    final index = (fraction * (content.pageCount - 1)).round();
    _scrollProgress.value = fraction;
    if (_currentIndex != index) {
      setState(() => _currentIndex = index);
    }
    _scheduleSave();
  }

  double get _progress {
    final content = _content;
    if (content == null || content.pageCount == 0) {
      return 0;
    }
    if (_vertical) {
      return _scrollProgress.value;
    }
    final perPage = 1 / content.pageCount;
    return ((_currentIndex + 1) * perPage).clamp(0.0, 1.0);
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 850), _persistProgress);
  }

  void _persistProgress() {
    final chapterId = widget.session.chapter.id;
    if (chapterId == null) {
      return;
    }
    final progress = _progress;
    if (progress <= 0) {
      return;
    }
    unawaited(
      _repository.saveProgress(
        libraryId: widget.session.entry.id!,
        chapterId: chapterId,
        progress: progress,
        completed: progress >= 0.98,
      ),
    );
    if (progress >= 0.98 && widget.session.chapter.isDownloaded) {
      unawaited(_downloads.autoDeleteIfFinished(chapterId));
    }
  }

  void _toggleChrome() {
    setState(() => _showChrome = !_showChrome);
  }

  void _changeLayout(MangaLayout layout) {
    ref.read(readerSettingsProvider.notifier).setMangaLayout(layout);
  }

  void _cycleLayout() {
    final current = ref.read(readerSettingsProvider).mangaLayout;
    final next = switch (current) {
      MangaLayout.vertical => MangaLayout.single,
      MangaLayout.single => MangaLayout.double,
      MangaLayout.double => MangaLayout.vertical,
    };
    _changeLayout(next);
  }

  void _goNextChapter() {
    final next = widget.session.nextChapter;
    final id = next?.id;
    if (next == null || id == null) {
      _showMessage("You're all caught up with this story.");
      return;
    }
    context.replace('/read/$id');
  }

  void _goPreviousChapter() {
    final previous = widget.session.previousChapter;
    final id = previous?.id;
    if (previous == null || id == null) {
      _showMessage('This is the first chapter.');
      return;
    }
    context.replace('/read/$id');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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

    final content = _content;
    await _repository.addBookmark(
      BookmarkDraft(
        libraryId: widget.session.entry.id!,
        chapterId: chapterId,
        progress: _progress,
        preview: content == null
            ? ''
            : 'Page ${_currentIndex + 1} of ${content.pageCount}',
      ),
    );
    ref.invalidate(bookmarksProvider(widget.session.entry.id!));
    _showMessage('Bookmark saved');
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
                      child: ListView.builder(
                        itemCount: indices.length,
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
                            child: InkWell(
                              onTap: () {
                                final id = chapter.id;
                                Navigator.of(context).pop();
                                if (id != null && !current && mounted) {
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

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readerSettingsProvider);
    _vertical = settings.mangaLayout == MangaLayout.vertical;
    final colors = context.colors;
    final content = _content;
    final bookmarks =
        ref.watch(bookmarksProvider(widget.session.entry.id!)).asData?.value ??
        const <Bookmark>[];
    final downloads =
        ref.watch(downloadsProvider).asData?.value ?? const <DownloadTask>[];
    final download = downloadForChapter(downloads, widget.session.chapter.id);

    return Scaffold(
      backgroundColor: const Color(0xFF0C0913),
      body: PopScope(
        child: Stack(
          children: [
            if (content != null)
              Positioned.fill(child: _buildPages(settings, content)),
            if (content != null && settings.brightness < 1)
              Positioned.fill(
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withValues(
                      alpha: (1 - settings.brightness.clamp(0.4, 1.0))
                          .toDouble(),
                    ),
                  ),
                ),
              ),
            if (_loading) const Positioned.fill(child: _ReaderLoading()),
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
                  child: ValueListenableBuilder<double>(
                    valueListenable: _scrollProgress,
                    builder: (_, _, _) => LinearProgressIndicator(
                      value: _progress,
                      minHeight: 3,
                      backgroundColor: Colors.transparent,
                      color: colors.primary,
                    ),
                  ),
                ),
              ),
              _buildTopBar(settings, content, bookmarks),
              if (_showChrome) _buildToolbar(settings, content, download),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPages(ReaderSettings settings, MangaContent content) {
    final pages = _PagedMangaView(
      key: ValueKey('paged-${settings.mangaLayout}-${settings.direction}'),
      content: content,
      initialPage: _currentIndex,
      doublePage: settings.mangaLayout == MangaLayout.double,
      reverse: settings.direction == ReadingDirection.rightToLeft,
      fit: settings.fit,
      doubleTapZoom: settings.doubleTapZoom,
      tapZoneAction: settings.tapZoneAction,
      pageBuilder: widget.pageBuilder,
      onPageChanged: _onIndexChanged,
      onToggleChrome: _toggleChrome,
      onNextChapter: _goNextChapter,
      onPreviousChapter: _goPreviousChapter,
      hasNextChapter: widget.session.nextChapter != null,
      hasPreviousChapter: widget.session.previousChapter != null,
    );

    final vertical = _VerticalMangaView(
      key: _verticalKey,
      preload: settings.preloadPages,
      content: content,
      doubleTapZoom: settings.doubleTapZoom,
      tapZoneAction: settings.tapZoneAction,
      pageBuilder: widget.pageBuilder,
      onProgress: _onScrollFraction,
      onToggleChrome: _toggleChrome,
      footer: _ChapterFooter(
        isLast: widget.session.nextChapter == null,
        onNext: _goNextChapter,
        onPrevious: _goPreviousChapter,
        hasPrevious: widget.session.previousChapter != null,
      ),
    );

    final blocked = ColorFiltered(
      colorFilter: const ColorFilter.matrix(_invertMatrix),
      child: pages,
    );

    return switch (settings.mangaLayout) {
      MangaLayout.vertical =>
        settings.nightPages
            ? ColorFiltered(
                colorFilter: const ColorFilter.matrix(_invertMatrix),
                child: vertical,
              )
            : vertical,
      MangaLayout.single ||
      MangaLayout.double => settings.nightPages ? blocked : pages,
    };
  }

  Widget _buildTopBar(
    ReaderSettings settings,
    MangaContent content,
    List<Bookmark> bookmarks,
  ) {
    final colors = context.colors;
    final bookmarked = _bookmarkAtCurrentSpot(bookmarks) != null;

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
                  Colors.black.withValues(alpha: 0.74),
                  Colors.transparent,
                ],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back to library',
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
                          color: colors.textSecondary,
                        ),
                      ),
                      Text(
                        widget.session.chapter.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleMedium?.copyWith(
                          color: colors.textPrimary,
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
                  color: bookmarked ? colors.primary : null,
                  onPressed: () => _toggleBookmark(bookmarks),
                  icon: Icon(
                    bookmarked ? AppIcons.bookmarks : AppIcons.bookmarkSimple,
                  ),
                ),
                IconButton(
                  tooltip: 'Bookmark list',
                  onPressed: _openBookmarks,
                  icon: const Icon(AppIcons.listDashes),
                ),
                IconButton(
                  tooltip: 'Chapter list',
                  onPressed: _openChapterList,
                  icon: const Icon(AppIcons.list),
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
    MangaContent content,
    DownloadTask? download,
  ) {
    final colors = context.colors;

    return Positioned(
      left: 0,
      right: 0,
      bottom: AppSpacing.md + MediaQuery.paddingOf(context).bottom,
      child: AnimatedSlide(
        duration: context.reduceMotion ? Duration.zero : AppMotion.standard,
        curve: AppMotion.softCurve,
        offset: _showChrome ? Offset.zero : const Offset(0, 1.4),
        child: Center(
          child: Material(
            color: colors.surface.withValues(alpha: 0.96),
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
                    IconButton(
                      tooltip: 'Chapter list',
                      onPressed: _openChapterList,
                      icon: const Icon(AppIcons.listDashes, size: 20),
                    ),
                    IconButton(
                      tooltip: 'Change layout (${settings.mangaLayout.label})',
                      onPressed: _cycleLayout,
                      icon: Icon(switch (settings.mangaLayout) {
                        MangaLayout.vertical => AppIcons.arrowsVertical,
                        MangaLayout.single => AppIcons.image,
                        MangaLayout.double => AppIcons.squaresFour,
                      }, size: 20),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: AppRadii.pillRadius,
                      ),
                      child: Text(
                        _pageLabel(settings, content),
                        style: context.textTheme.labelMedium?.copyWith(
                          color: colors.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: settings.nightPages
                          ? 'Day pages'
                          : 'Night pages',
                      onPressed: () => ref
                          .read(readerSettingsProvider.notifier)
                          .setNightPages(!settings.nightPages),
                      icon: Icon(
                        settings.nightPages ? AppIcons.sun : AppIcons.moon,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Reader settings',
                      onPressed: _openSettings,
                      icon: const Icon(AppIcons.slidersHorizontal, size: 20),
                    ),
                    IconButton(
                      tooltip: _downloadTooltip(download),
                      onPressed: download?.isComplete ?? false
                          ? () => _showMessage(
                              'This chapter is saved for offline reading.',
                            )
                          : _downloadChapter,
                      icon: (download?.isActive ?? false)
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                value: download!.progress > 0
                                    ? download.progress
                                    : null,
                                color: colors.primary,
                              ),
                            )
                          : Icon(
                              download?.isComplete ?? false
                                  ? AppIcons.checkCircle
                                  : AppIcons.download,
                              size: 20,
                              color: download?.isComplete ?? false
                                  ? colors.success
                                  : null,
                            ),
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

  String _pageLabel(ReaderSettings settings, MangaContent content) {
    final total = content.pageCount;
    if (settings.mangaLayout == MangaLayout.double &&
        _currentIndex + 1 < total) {
      return '${_currentIndex + 1}–${_currentIndex + 2} / $total';
    }
    return '${_currentIndex + 1} / $total';
  }
}

const List<double> _invertMatrix = [
  -1, 0, 0, 0, 255, //
  0, -1, 0, 0, 255, //
  0, 0, -1, 0, 255, //
  0, 0, 0, 1, 0, //
];

class _PagedMangaView extends StatefulWidget {
  const _PagedMangaView({
    super.key,
    required this.content,
    required this.initialPage,
    required this.doublePage,
    required this.reverse,
    required this.fit,
    required this.doubleTapZoom,
    required this.tapZoneAction,
    required this.pageBuilder,
    required this.onPageChanged,
    required this.onToggleChrome,
    required this.onNextChapter,
    required this.onPreviousChapter,
    required this.hasNextChapter,
    required this.hasPreviousChapter,
  });

  final MangaContent content;
  final int initialPage;
  final bool doublePage;
  final bool reverse;
  final ReaderFit fit;
  final bool doubleTapZoom;
  final TapZoneAction tapZoneAction;
  final MangaPageBuilder? pageBuilder;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onToggleChrome;
  final VoidCallback onNextChapter;
  final VoidCallback onPreviousChapter;
  final bool hasNextChapter;
  final bool hasPreviousChapter;

  @override
  State<_PagedMangaView> createState() => _PagedMangaViewState();
}

class _PagedMangaViewState extends State<_PagedMangaView> {
  late final PageController _controller;
  late int _spread;

  int get _pageCount => widget.content.pageCount;

  int get _spreadCount =>
      widget.doublePage ? (_pageCount + 1) ~/ 2 : _pageCount;

  @override
  void initState() {
    super.initState();
    final initial = widget.doublePage
        ? widget.initialPage ~/ 2
        : widget.initialPage;
    _spread = initial.clamp(0, _spreadCount - 1);
    _controller = PageController(initialPage: _spread);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap(TapUpDetails details, double width) {
    final zone = details.localPosition.dx / width;
    if (widget.tapZoneAction == TapZoneAction.toggleControls ||
        (zone >= 0.34 && zone <= 0.66)) {
      widget.onToggleChrome();
      return;
    }

    final left = zone < 0.34;
    final forward = widget.reverse ? left : !left;

    if (forward) {
      final atEnd = _controller.page?.round() == _spreadCount - 1;
      if (atEnd) {
        if (widget.hasNextChapter) {
          widget.onNextChapter();
        } else {
          widget.onToggleChrome();
        }
        return;
      }
      _controller.nextPage(
        duration: context.reduceMotion ? Duration.zero : AppMotion.gentle,
        curve: AppMotion.softCurve,
      );
    } else {
      final atStart = (_controller.page?.round() ?? 0) == 0;
      if (atStart) {
        if (widget.hasPreviousChapter) {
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
    final fit = widget.fit == ReaderFit.width
        ? BoxFit.fitWidth
        : BoxFit.fitHeight;
    final isLast = _spread == _spreadCount - 1;

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTap(details, constraints.maxWidth),
          child: Stack(
            children: [
              PageView.builder(
                controller: _controller,
                reverse: widget.reverse,
                itemCount: _spreadCount,
                onPageChanged: (spread) {
                  final index = widget.doublePage ? spread * 2 : spread;
                  setState(() => _spread = spread);
                  widget.onPageChanged(index);
                },
                itemBuilder: (context, spread) {
                  if (!widget.doublePage) {
                    return _MangaPage(
                      url: widget.content.pages[spread],
                      fit: fit,
                      zoomEnabled: true,
                      doubleTapZoom: widget.doubleTapZoom,
                      pageBuilder: widget.pageBuilder,
                      pageNumber: spread + 1,
                      total: _pageCount,
                    );
                  }

                  final first = spread * 2;
                  final second = first + 1;
                  final pages = <Widget>[
                    Expanded(
                      child: _MangaPage(
                        url: widget.content.pages[first],
                        fit: fit,
                        zoomEnabled: true,
                        doubleTapZoom: widget.doubleTapZoom,
                        pageBuilder: widget.pageBuilder,
                        pageNumber: first + 1,
                        total: _pageCount,
                      ),
                    ),
                    if (second < _pageCount)
                      Expanded(
                        child: _MangaPage(
                          url: widget.content.pages[second],
                          fit: fit,
                          zoomEnabled: true,
                          doubleTapZoom: widget.doubleTapZoom,
                          pageBuilder: widget.pageBuilder,
                          pageNumber: second + 1,
                          total: _pageCount,
                        ),
                      ),
                  ];
                  return Row(
                    textDirection: widget.reverse
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    children: pages,
                  );
                },
              ),
              if (isLast)
                Positioned(
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                  bottom:
                      AppSpacing.huge + MediaQuery.paddingOf(context).bottom,
                  child: _ChapterFooter(
                    isLast: !widget.hasNextChapter,
                    onNext: widget.onNextChapter,
                    onPrevious: widget.onPreviousChapter,
                    hasPrevious: widget.hasPreviousChapter,
                    floating: true,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _VerticalMangaView extends StatefulWidget {
  const _VerticalMangaView({
    super.key,
    required this.preload,
    required this.content,
    required this.doubleTapZoom,
    required this.tapZoneAction,
    required this.pageBuilder,
    required this.onProgress,
    required this.onToggleChrome,
    required this.footer,
  });

  final bool preload;
  final MangaContent content;
  final bool doubleTapZoom;
  final TapZoneAction tapZoneAction;
  final MangaPageBuilder? pageBuilder;
  final ValueChanged<double> onProgress;
  final VoidCallback onToggleChrome;
  final Widget footer;

  @override
  State<_VerticalMangaView> createState() => _VerticalMangaViewState();
}

class _VerticalMangaViewState extends State<_VerticalMangaView> {
  // Retain dimensions, not decoded bitmaps, when a page leaves the cache.
  final _ratios = <Uri, double>{};
  final ScrollController _scroll = ScrollController();
  final TransformationController _transform = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_reportProgress);
    _transform.addListener(_onTransform);
  }

  @override
  void dispose() {
    _scroll.removeListener(_reportProgress);
    _scroll.dispose();
    _transform.removeListener(_onTransform);
    _transform.dispose();
    super.dispose();
  }

  void _onTransform() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.02;
    if (zoomed != _zoomed) {
      setState(() => _zoomed = zoomed);
    }
  }

  void _reportProgress() {
    if (!_scroll.hasClients) {
      return;
    }
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) {
      widget.onProgress(0);
      return;
    }
    widget.onProgress((_scroll.position.pixels / max).clamp(0.0, 1.0));
  }

  void jumpToFraction(double fraction) {
    if (!_scroll.hasClients) {
      return;
    }
    final max = _scroll.position.maxScrollExtent;
    if (max > 0) {
      _scroll.jumpTo((max * fraction).clamp(0.0, max));
    }
  }

  void _handleTap(TapUpDetails details, double width) {
    final zone = details.localPosition.dx / width;
    if (widget.tapZoneAction == TapZoneAction.toggleControls ||
        (zone >= 0.34 && zone <= 0.66)) {
      widget.onToggleChrome();
      return;
    }

    if (!_scroll.hasClients) {
      return;
    }
    final direction = zone < 0.34 ? -1 : 1;
    final target =
        _scroll.position.pixels +
        direction * _scroll.position.viewportDimension * 0.85;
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final pages = CustomScrollView(
          controller: _scroll,
          scrollCacheExtent: ScrollCacheExtent.viewport(widget.preload ? 2 : 0),
          physics: _zoomed
              ? const NeverScrollableScrollPhysics()
              : const ClampingScrollPhysics(),
          slivers: [
            _PageList(
              delegate: SliverChildBuilderDelegate((context, index) {
                if (index == widget.content.pageCount) {
                  return SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xxl,
                        horizontal: AppSpacing.lg,
                      ),
                      child: widget.footer,
                    ),
                  );
                }
                return _MangaPage(
                  url: widget.content.pages[index],
                  fit: BoxFit.fitWidth,
                  zoomEnabled: false,
                  doubleTapZoom: false,
                  pageBuilder: widget.pageBuilder,
                  pageNumber: index + 1,
                  total: widget.content.pageCount,
                  vertical: true,
                  ratios: _ratios,
                );
              }, childCount: widget.content.pageCount + 1),
            ),
          ],
        );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTap(details, constraints.maxWidth),
          child: InteractiveViewer(
            transformationController: _transform,
            minScale: 1,
            maxScale: 4,
            panEnabled: _zoomed,
            // Mouse wheels scroll the list. Pinch gestures still zoom.
            scaleFactor: double.infinity,
            child: pages,
          ),
        );
      },
    );
  }
}

class _PageList extends SliverList {
  const _PageList({required super.delegate});

  @override
  RenderSliverList createRenderObject(BuildContext context) =>
      _AnchoredPages(childManager: context as SliverMultiBoxAdaptorElement);
}

/// When a cached image above the viewport replaces its placeholder, keep
/// the first visible page in place without interrupting an active fling.
class _AnchoredPages extends RenderSliverList {
  _AnchoredPages({required super.childManager});

  @override
  void performLayout() {
    RenderBox? anchor;
    double before = 0;
    for (var page = firstChild; page != null; page = childAfter(page)) {
      final offset = childScrollOffset(page);
      if (offset == null || offset > constraints.scrollOffset) break;
      anchor = page;
      before = offset;
    }
    super.performLayout();
    if (anchor == null ||
        anchor.parent != this ||
        geometry?.scrollOffsetCorrection != null) {
      return;
    }
    final shift = (childScrollOffset(anchor) ?? before) - before;
    if (shift.abs() > 0.01) {
      geometry = SliverGeometry(scrollOffsetCorrection: shift);
    }
  }
}

ImageProvider _pageProvider(Uri url) => url.scheme == 'file'
    ? FileImage(File(url.toFilePath()))
    : NetworkImage(url.toString());

class _MangaPage extends StatefulWidget {
  const _MangaPage({
    required this.url,
    required this.fit,
    required this.zoomEnabled,
    required this.doubleTapZoom,
    required this.pageBuilder,
    required this.pageNumber,
    required this.total,
    this.vertical = false,
    this.ratios,
  });

  final Uri url;
  final BoxFit fit;
  final bool zoomEnabled;
  final bool doubleTapZoom;
  final MangaPageBuilder? pageBuilder;
  final int pageNumber;
  final int total;
  final bool vertical;
  final Map<Uri, double>? ratios;

  @override
  State<_MangaPage> createState() => _MangaPageState();
}

class _MangaPageState extends State<_MangaPage> {
  final TransformationController _transform = TransformationController();
  TapDownDetails? _doubleTapDetails;

  Widget _buildImage() {
    final custom = widget.pageBuilder?.call(context, widget.url, widget.fit);
    if (custom != null) {
      return custom;
    }

    Widget reserveSpace(Widget child) => widget.vertical
        ? AspectRatio(
            aspectRatio: widget.ratios?[widget.url] ?? 2 / 3,
            child: child,
          )
        : child;

    return Image(
      image: _pageProvider(widget.url),
      excludeFromSemantics: true,
      fit: widget.fit,
      alignment: Alignment.center,
      width: widget.vertical ? double.infinity : null,
      filterQuality: FilterQuality.medium,
      frameBuilder: (context, child, frame, _) {
        if (frame != null) {
          if (child case RawImage(image: final image?)) {
            widget.ratios?[widget.url] = image.width / image.height;
          }
          return child;
        }
        return reserveSpace(
          ColoredBox(
            color: context.colors.surfaceMuted,
            child: const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) => reserveSpace(
        _PageError(pageNumber: widget.pageNumber, total: widget.total),
      ),
    );
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transform.value.getMaxScaleOnAxis() > 1.02) {
      _transform.value = Matrix4.identity();
      return;
    }

    final position = _doubleTapDetails?.localPosition ?? Offset.zero;
    const scale = 2.6;
    _transform.value = Matrix4.identity()
      ..translateByDouble(position.dx, position.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-position.dx, -position.dy, 0, 1);
  }

  @override
  Widget build(BuildContext context) {
    final image = ClipRRect(
      borderRadius: widget.vertical ? BorderRadius.zero : AppRadii.pageRadius,
      child: ClipRect(
        child: widget.vertical
            ? SizedBox(width: double.infinity, child: _buildImage())
            : SizedBox.expand(child: _buildImage()),
      ),
    );

    final content = widget.zoomEnabled
        ? InteractiveViewer(
            transformationController: _transform,
            minScale: 1,
            maxScale: 4,
            panEnabled: true,
            scaleEnabled: true,
            child: image,
          )
        : image;

    return Semantics(
      image: true,
      label: 'Page ${widget.pageNumber} of ${widget.total}',
      child: Padding(
        padding: widget.vertical
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
        child: widget.zoomEnabled && widget.doubleTapZoom
            ? GestureDetector(
                onDoubleTapDown: (details) => _doubleTapDetails = details,
                onDoubleTap: _toggleZoom,
                child: content,
              )
            : content,
      ),
    );
  }
}

class _PageError extends StatelessWidget {
  const _PageError({required this.pageNumber, required this.total});

  final int pageNumber;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return ColoredBox(
      color: colors.surfaceMuted,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.image, size: 32, color: colors.textSecondary),
              const SizedBox(height: AppSpacing.sm),
              Text(
                "This page didn't load",
                style: context.textTheme.titleSmall?.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Page $pageNumber of $total',
                style: context.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChapterFooter extends StatelessWidget {
  const _ChapterFooter({
    required this.isLast,
    required this.onNext,
    required this.onPrevious,
    required this.hasPrevious,
    this.floating = false,
  });

  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final bool hasPrevious;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isLast ? AppIcons.checkCircle : AppIcons.bookOpen,
          size: 28,
          color: isLast ? colors.success : colors.primary,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          isLast ? "You're all caught up" : 'End of chapter',
          style: context.textTheme.titleSmall?.copyWith(
            color: colors.textPrimary,
          ),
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

    if (!floating) {
      return content;
    }

    return Material(
      color: colors.surface.withValues(alpha: 0.94),
      borderRadius: AppRadii.cardRadius,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: content,
      ),
    );
  }
}
