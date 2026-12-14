import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/relative_time.dart';
import '../../../../core/widgets/content_artwork.dart';
import '../../domain/history_item.dart';

/// A compact history row with cover art, progress, and a remove action.
class HistoryRow extends StatelessWidget {
  const HistoryRow({
    super.key,
    required this.item,
    this.onOpen,
    this.onRemove,
    this.now,
  });

  final HistoryItem item;
  final VoidCallback? onOpen;
  final VoidCallback? onRemove;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final progress = item.completed ? 1.0 : item.progress;

    return Material(
      key: ValueKey('history-row-${item.libraryId}-${item.chapterId}'),
      color: colors.surface,
      borderRadius: AppRadii.cardRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.canOpen ? onOpen : null,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _cover(),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.entry.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleSmall?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.chapterLabel,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          relativeTime(item.updatedAt, now: now),
                          style: context.textTheme.labelSmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (item.completed)
                          Icon(
                            AppIcons.checkCircle,
                            size: 13,
                            color: colors.success,
                          )
                        else
                          Icon(
                            AppIcons.playCircle,
                            size: 13,
                            color: colors.primary,
                          ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: AppRadii.pillRadius,
                            child: LinearProgressIndicator(
                              semanticsLabel: 'Chapter progress',
                              minHeight: 4,
                              value: progress,
                              backgroundColor: colors.surfaceMuted,
                              color: item.completed
                                  ? colors.success
                                  : colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          item.completed
                              ? 'Finished'
                              : '${(item.progress * 100).round()}%',
                          style: context.textTheme.labelSmall?.copyWith(
                            color: item.completed
                                ? colors.success
                                : colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey(
                  'history-remove-${item.libraryId}-${item.chapterId}',
                ),
                tooltip: 'Remove from history',
                visualDensity: VisualDensity.compact,
                onPressed: onRemove,
                icon: Icon(
                  AppIcons.close,
                  size: 17,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cover() {
    final thumbnail = item.chapter?.thumbnailUrl?.trim();
    final cover = item.entry.coverUrl?.trim();
    final artwork = thumbnail != null && thumbnail.isNotEmpty
        ? thumbnail
        : cover != null && cover.isNotEmpty
        ? cover
        : null;

    return ClipRRect(
      borderRadius: AppRadii.thumbRadius,
      child: SizedBox(
        width: 44,
        height: 58,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: contentPalette(item.entry.type, item.entry.title),
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Icon(
                  contentIcon(item.entry.type),
                  size: 20,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              if (artwork != null)
                Image.network(
                  artwork,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  loadingBuilder: (context, child, progress) =>
                      progress == null ? child : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
