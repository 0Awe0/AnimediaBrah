import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/content_type.dart';
import '../../../../domain/entities/download_task.dart';
import '../../domain/download_storage_summary.dart';

/// One queue row: thumbnail, title, status, progress, and actions.
class DownloadRow extends StatelessWidget {
  const DownloadRow({
    super.key,
    required this.task,
    this.onOpen,
    this.onTogglePause,
    this.onRetry,
    this.onRemove,
  });

  final DownloadTask task;
  final VoidCallback? onOpen;
  final VoidCallback? onTogglePause;
  final VoidCallback? onRetry;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final finished = task.status == DownloadStatus.completed;

    return Material(
      key: ValueKey('download-row-${task.id}'),
      color: colors.surface,
      borderRadius: AppRadii.cardRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: finished ? onOpen : null,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _thumbnail(context),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.entryTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleSmall?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      task.chapterTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (finished)
                      _finishedLine(context)
                    else ...[
                      _statusLine(context),
                      if (task.status == DownloadStatus.downloading ||
                          task.status == DownloadStatus.queued ||
                          task.status == DownloadStatus.paused) ...[
                        const SizedBox(height: 6),
                        _progressBar(context),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              _actions(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumbnail(BuildContext context) {
    final colors = context.colors;
    final glow = _paletteFor(task.type, task.entryTitle);

    return Container(
      width: 52,
      height: 68,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: glow,
        ),
        borderRadius: AppRadii.thumbRadius,
      ),
      child: Stack(
        children: [
          Center(
            child: Icon(
              _iconFor(task.type),
              size: 24,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
          if (task.status == DownloadStatus.completed)
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: colors.success,
                  shape: BoxShape.circle,
                ),
                child: Icon(AppIcons.check, size: 9, color: colors.onSecondary),
              ),
            ),
        ],
      ),
    );
  }

  Widget _finishedLine(BuildContext context) {
    final colors = context.colors;

    return Row(
      children: [
        Icon(AppIcons.checkCircle, size: 14, color: colors.success),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            'Saved offline · ${formatByteSize(task.bytesDownloaded)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelSmall?.copyWith(
              color: colors.success,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusLine(BuildContext context) {
    final colors = context.colors;
    final color = _statusColor(colors);
    final label = switch (task.status) {
      DownloadStatus.queued => 'Waiting in the queue',
      DownloadStatus.downloading =>
        'Downloading ${(task.progress * 100).round()}%',
      DownloadStatus.paused => 'Paused ${(task.progress * 100).round()}%',
      DownloadStatus.failed => task.error ?? 'Download failed',
      DownloadStatus.completed => 'Saved offline',
    };

    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelSmall?.copyWith(color: color),
          ),
        ),
        if (task.bytesDownloaded > 0) ...[
          const SizedBox(width: AppSpacing.xxs),
          Text(
            formatByteSize(task.bytesDownloaded),
            style: context.textTheme.labelSmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  Widget _progressBar(BuildContext context) {
    final colors = context.colors;

    return ClipRRect(
      borderRadius: AppRadii.pillRadius,
      child: LinearProgressIndicator(
        minHeight: 5,
        value: task.progress.clamp(0, 1),
        backgroundColor: colors.surfaceMuted,
        color: task.status == DownloadStatus.paused
            ? colors.secondary
            : colors.primary,
      ),
    );
  }

  Widget _actions(BuildContext context) {
    final colors = context.colors;

    final primary = switch (task.status) {
      DownloadStatus.queued || DownloadStatus.downloading => IconButton(
        key: ValueKey('download-toggle-${task.id}'),
        tooltip: 'Pause download',
        visualDensity: VisualDensity.compact,
        onPressed: onTogglePause,
        icon: Icon(AppIcons.pause, size: 19, color: colors.primary),
      ),
      DownloadStatus.paused => IconButton(
        key: ValueKey('download-toggle-${task.id}'),
        tooltip: 'Resume download',
        visualDensity: VisualDensity.compact,
        onPressed: onTogglePause,
        icon: Icon(AppIcons.play, size: 19, color: colors.primary),
      ),
      DownloadStatus.failed => IconButton(
        key: ValueKey('download-retry-${task.id}'),
        tooltip: 'Retry download',
        visualDensity: VisualDensity.compact,
        onPressed: onRetry,
        icon: Icon(AppIcons.arrowClockwise, size: 19, color: colors.primary),
      ),
      DownloadStatus.completed => const SizedBox(width: AppSpacing.xxs),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        primary,
        IconButton(
          key: ValueKey('download-remove-${task.id}'),
          tooltip: 'Remove download',
          visualDensity: VisualDensity.compact,
          onPressed: onRemove,
          icon: Icon(AppIcons.trash, size: 18, color: colors.textSecondary),
        ),
      ],
    );
  }

  Color _statusColor(AnimediaColors colors) {
    return switch (task.status) {
      DownloadStatus.queued || DownloadStatus.downloading => colors.primary,
      DownloadStatus.paused => colors.secondary,
      DownloadStatus.failed => colors.error,
      DownloadStatus.completed => colors.success,
    };
  }
}

IconData _iconFor(ContentType type) {
  return switch (type) {
    ContentType.manga => AppIcons.image,
    ContentType.novel => AppIcons.bookOpen,
    ContentType.anime => AppIcons.television,
  };
}

List<Color> _paletteFor(ContentType type, String title) {
  final palettes = switch (type) {
    ContentType.manga => const [
      [Color(0xFFB23A7A), Color(0xFF6B3FA0)],
      [Color(0xFFA8448C), Color(0xFF4B4FA8)],
      [Color(0xFF8C3A9E), Color(0xFFB24A6B)],
    ],
    ContentType.novel => const [
      [Color(0xFF3F6BB2), Color(0xFF6B3FA0)],
      [Color(0xFF40699E), Color(0xFF9E4A8C)],
      [Color(0xFF4B4FA8), Color(0xFF3F8CB2)],
    ],
    ContentType.anime => const [
      [Color(0xFF8A3A9E), Color(0xFF3F4FA8)],
      [Color(0xFF6B3FA0), Color(0xFFB24A6B)],
      [Color(0xFF3F5BB2), Color(0xFF8C3A9E)],
    ],
  };

  return palettes[title.hashCode.abs() % palettes.length];
}
