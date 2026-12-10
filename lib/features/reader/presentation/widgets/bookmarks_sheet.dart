import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../domain/entities/bookmark.dart';
import '../../../../domain/entities/chapter.dart';
import '../reader_providers.dart';

/// A bottom sheet listing every bookmark in the current title.
class BookmarksSheet extends ConsumerWidget {
  const BookmarksSheet({super.key, required this.session, this.onOpenChapter});

  final ReaderSession session;
  final ValueChanged<int>? onOpenChapter;

  int get libraryId => session.entry.id!;
  List<Chapter> get chapters => session.chapters;

  Chapter? _chapterFor(int id) {
    for (final chapter in chapters) {
      if (chapter.id == id) {
        return chapter;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final bookmarks = ref.watch(bookmarksProvider(libraryId));

    return SafeArea(
      top: false,
      child: FractionallySizedBox(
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
              Text('Bookmarks', style: context.textTheme.titleLarge),
              Text(
                'Saved spots in this title',
                style: context.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: bookmarks.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(color: colors.primary),
                  ),
                  error: (error, stackTrace) => Center(
                    child: Text(
                      "Couldn't load your bookmarks.",
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AppLogo(size: 56),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'No bookmarks yet',
                                style: context.textTheme.titleSmall,
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                'Tap the bookmark icon while reading to save '
                                'your spot.',
                                textAlign: TextAlign.center,
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: AppSpacing.xs),
                      itemBuilder: (context, index) {
                        final bookmark = items[index];
                        return _BookmarkRow(
                          bookmark: bookmark,
                          chapter: _chapterFor(bookmark.chapterId),
                          onOpen: onOpenChapter == null
                              ? null
                              : () => onOpenChapter!(bookmark.chapterId),
                          onDelete: bookmark.id == null
                              ? null
                              : () async {
                                  await ref
                                      .read(libraryRepositoryProvider)
                                      .deleteBookmark(bookmark.id!);
                                  if (context.mounted) {
                                    ref.invalidate(
                                      bookmarksProvider(libraryId),
                                    );
                                  }
                                },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookmarkRow extends StatelessWidget {
  const _BookmarkRow({
    required this.bookmark,
    required this.chapter,
    required this.onOpen,
    required this.onDelete,
  });

  final Bookmark bookmark;
  final Chapter? chapter;
  final VoidCallback? onOpen;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final title = chapter?.title ?? 'Chapter ${bookmark.chapterId}';
    final preview = bookmark.preview.trim();
    final percent = (bookmark.progress * 100).round();

    return Material(
      color: colors.surface,
      borderRadius: AppRadii.cardRadius,
      child: InkWell(
        borderRadius: AppRadii.cardRadius,
        onTap: onOpen == null
            ? null
            : () {
                Navigator.of(context).pop();
                onOpen!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  AppIcons.bookmarkSimple,
                  size: 18,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodyMedium?.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '$percent%',
                          style: context.textTheme.labelSmall?.copyWith(
                            color: colors.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (preview.isNotEmpty)
                      Text(
                        preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove bookmark',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: Icon(
                  AppIcons.trash,
                  size: 18,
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
