import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/download_storage_summary.dart';

/// The storage meter that sits at the top of the downloads screen.
class DownloadStorageMeter extends StatelessWidget {
  const DownloadStorageMeter({
    super.key,
    required this.summary,
    required this.onManage,
  });

  final DownloadStorageSummary summary;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  borderRadius: AppRadii.thumbRadius,
                ),
                child: Icon(
                  AppIcons.cloudArrowDown,
                  color: colors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Storage used',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.labelLarge?.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      formatByteSize(summary.totalBytes),
                      key: const Key('downloads-storage-total'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleLarge?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const Key('downloads-manage-storage'),
                onPressed: onManage,
                child: const Text('Manage'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _meter(context),
          if (summary.completedCount > 0 ||
              summary.activeCount > 0 ||
              summary.pausedCount > 0 ||
              summary.failedCount > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              children: [
                if (summary.completedCount > 0)
                  _legend(
                    context,
                    colors.success,
                    '${summary.completedCount} saved',
                  ),
                if (summary.activeCount > 0)
                  _legend(
                    context,
                    colors.primary,
                    '${summary.activeCount} in queue',
                  ),
                if (summary.pausedCount > 0)
                  _legend(
                    context,
                    colors.secondary,
                    '${summary.pausedCount} paused',
                  ),
                if (summary.failedCount > 0)
                  _legend(
                    context,
                    colors.error,
                    '${summary.failedCount} failed',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _meter(BuildContext context) {
    final colors = context.colors;
    final total = summary.totalBytes;

    return ClipRRect(
      borderRadius: AppRadii.pillRadius,
      child: SizedBox(
        height: 8,
        child: total <= 0
            ? ColoredBox(color: colors.surfaceMuted)
            : Row(
                children: [
                  for (final segment in _segments(colors))
                    Expanded(
                      flex: _flex(segment.bytes, total),
                      child: ColoredBox(color: segment.color),
                    ),
                ],
              ),
      ),
    );
  }

  List<({int bytes, Color color})> _segments(AnimediaColors colors) {
    return [
      if (summary.completedBytes > 0)
        (bytes: summary.completedBytes, color: colors.success),
      if (summary.activeBytes > 0)
        (bytes: summary.activeBytes, color: colors.primary),
      if (summary.pausedBytes > 0)
        (bytes: summary.pausedBytes, color: colors.secondary),
      if (summary.failedBytes > 0)
        (bytes: summary.failedBytes, color: colors.error),
    ];
  }

  int _flex(int bytes, int total) {
    return math.max(1, (bytes * 1000 / total).round());
  }

  Widget _legend(BuildContext context, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: context.textTheme.labelSmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      ],
    );
  }
}
