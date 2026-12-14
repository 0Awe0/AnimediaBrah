import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/content_type.dart';
import '../../../../domain/entities/download_task.dart';
import '../../domain/download_storage_summary.dart';
import '../download_actions.dart';
import '../download_providers.dart';

/// Bottom sheet with the storage breakdown, cleanup actions, and options.
class DownloadStorageManagerSheet extends ConsumerStatefulWidget {
  const DownloadStorageManagerSheet({super.key});

  @override
  ConsumerState<DownloadStorageManagerSheet> createState() =>
      _DownloadStorageManagerSheetState();
}

class _DownloadStorageManagerSheetState
    extends ConsumerState<DownloadStorageManagerSheet> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final summary = ref.watch(downloadStorageSummaryProvider);
    final groups = ref.watch(allDownloadGroupsProvider);
    final preferences = ref.watch(downloadPreferencesProvider);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 620),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.success.withValues(alpha: 0.14),
                    borderRadius: AppRadii.thumbRadius,
                  ),
                  child: Icon(AppIcons.folder, color: colors.success, size: 22),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Storage manager',
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.isEmpty
                            ? 'Everything is tidy.'
                            : '${formatByteSize(summary.totalBytes)} across '
                                  '${summary.totalCount} '
                                  '${summary.totalCount == 1 ? 'download' : 'downloads'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: AppRadii.cardRadius,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _stat(
                          context,
                          'Saved',
                          formatByteSize(summary.completedBytes),
                          colors.success,
                        ),
                      ),
                      Expanded(
                        child: _stat(
                          context,
                          'In queue',
                          formatByteSize(summary.activeBytes),
                          colors.primary,
                        ),
                      ),
                      Expanded(
                        child: _stat(
                          context,
                          'Paused',
                          formatByteSize(summary.pausedBytes),
                          colors.secondary,
                        ),
                      ),
                    ],
                  ),
                  if (summary.bytesByType.values.any((bytes) => bytes > 0)) ...[
                    const SizedBox(height: AppSpacing.sm),
                    const Divider(),
                    const SizedBox(height: AppSpacing.xxs),
                    for (final type in ContentType.values)
                      if ((summary.bytesByType[type] ?? 0) > 0)
                        _typeRow(context, type, summary.bytesByType[type]!),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Free up space',
              style: context.textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            _cleanupTile(
              context,
              key: const Key('storage-clear-completed'),
              icon: AppIcons.checkCircle,
              color: colors.success,
              title: 'Remove finished downloads',
              subtitle:
                  '${groups.completed.length} '
                  '${groups.completed.length == 1 ? 'file' : 'files'} · '
                  '${formatByteSize(summary.completedBytes)}',
              enabled: groups.completed.isNotEmpty && !_busy,
              onPressed: () => _clear('finished downloads', groups.completed),
            ),
            if (groups.failed.isNotEmpty)
              _cleanupTile(
                context,
                key: const Key('storage-clear-failed'),
                icon: AppIcons.warningCircle,
                color: colors.error,
                title: 'Remove failed downloads',
                subtitle:
                    '${groups.failed.length} '
                    '${groups.failed.length == 1 ? 'item' : 'items'} · '
                    '${formatByteSize(summary.failedBytes)}',
                enabled: !_busy,
                onPressed: () => _clear('failed downloads', groups.failed),
              ),
            _cleanupTile(
              context,
              key: const Key('storage-clear-all'),
              icon: AppIcons.trash,
              color: colors.error,
              title: 'Remove all downloads',
              subtitle: 'Delete every saved and queued file',
              enabled: !summary.isEmpty && !_busy,
              onPressed: () => _clear('all downloads', [
                ...groups.active,
                ...groups.paused,
                ...groups.failed,
                ...groups.completed,
              ]),
            ),
            const SizedBox(height: AppSpacing.xs),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Download options',
              style: context.textTheme.labelLarge?.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            SwitchListTile.adaptive(
              key: const Key('storage-wifi-switch'),
              contentPadding: EdgeInsets.zero,
              secondary: Icon(AppIcons.wifiHigh, color: colors.primary),
              title: const Text('Wi-Fi only'),
              subtitle: const Text('Wait for Wi-Fi or Ethernet'),
              value: preferences.wifiOnly,
              onChanged: (value) => ref
                  .read(downloadPreferencesProvider.notifier)
                  .setWifiOnly(value),
            ),
            SwitchListTile.adaptive(
              key: const Key('storage-autodelete-switch'),
              contentPadding: EdgeInsets.zero,
              secondary: Icon(AppIcons.clock, color: colors.primary),
              title: const Text('Auto-delete when finished'),
              subtitle: const Text('Remove the file after you finish reading'),
              value: preferences.autoDeleteFinished,
              onChanged: (value) => ref
                  .read(downloadPreferencesProvider.notifier)
                  .setAutoDeleteFinished(value),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.labelSmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.labelLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _typeRow(BuildContext context, ContentType type, int bytes) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(_iconFor(type), size: 15, color: colors.textSecondary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              _labelFor(type),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.bodySmall?.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          Text(
            formatByteSize(bytes),
            style: context.textTheme.labelSmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cleanupTile(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return ListTile(
      key: key,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: enabled ? color : context.colors.outline),
      title: Text(title),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: TextButton(
        onPressed: enabled ? onPressed : null,
        child: const Text('Clear'),
      ),
    );
  }

  Future<void> _clear(String label, List<DownloadTask> tasks) async {
    if (tasks.isEmpty || _busy) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove $label?'),
        content: Text(
          'This frees the saved files. You can download them again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('storage-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    setState(() => _busy = true);
    final removed = await removeDownloads(
      ref.read(downloadManagerProvider),
      tasks,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            removed == 0
                ? "Couldn't remove those files."
                : 'Removed $removed '
                      '${removed == 1 ? 'download' : 'downloads'}.',
          ),
        ),
      );
  }
}

IconData _iconFor(ContentType type) {
  return switch (type) {
    ContentType.manga => AppIcons.image,
    ContentType.novel => AppIcons.bookOpen,
    ContentType.anime => AppIcons.television,
  };
}

String _labelFor(ContentType type) {
  return switch (type) {
    ContentType.manga => 'Manga pages',
    ContentType.novel => 'Novel text',
    ContentType.anime => 'Anime video',
  };
}
