import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/download_task.dart';
import '../domain/download_storage_summary.dart';
import 'download_actions.dart';
import 'download_providers.dart';
import 'widgets/download_row.dart';
import 'widgets/download_storage_meter.dart';
import 'widgets/storage_manager_sheet.dart';

/// The download queue, storage meter, and offline library.
class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(downloadsProvider);
    final groups = ref.watch(downloadGroupsProvider);
    final summary = ref.watch(downloadStorageSummaryProvider);
    final hiddenCount = ref.watch(hiddenDownloadCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          if (groups.active.isNotEmpty)
            IconButton(
              key: const Key('downloads-pause-all'),
              tooltip: 'Pause all',
              onPressed: () => _run(
                context,
                () => pauseAllDownloads(ref.read(downloadManagerProvider)),
              ),
              icon: const Icon(AppIcons.pause),
            ),
          if (groups.paused.isNotEmpty)
            IconButton(
              key: const Key('downloads-resume-all'),
              tooltip: 'Resume paused',
              onPressed: () => _run(
                context,
                () => resumePausedDownloads(ref.read(downloadManagerProvider)),
              ),
              icon: const Icon(AppIcons.play),
            ),
          IconButton(
            key: const Key('downloads-storage-button'),
            tooltip: 'Storage manager',
            onPressed: () => _openStorage(context),
            icon: const Icon(AppIcons.slidersHorizontal),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: switch (tasks) {
        AsyncValue(hasValue: false, isLoading: true) => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLogo(size: 64, pose: MascotPose.loading),
              SizedBox(height: AppSpacing.sm),
              Text('Loading downloads…'),
            ],
          ),
        ),
        AsyncValue(hasValue: false, hasError: true) => _ErrorState(
          onRetry: () => ref.invalidate(downloadsProvider),
        ),
        _ when groups.isEmpty && hiddenCount == 0 => const _EmptyState(),
        _ => _QueueView(
          groups: groups,
          summary: summary,
          hiddenCount: hiddenCount,
        ),
      },
    );
  }

  Future<void> _run(
    BuildContext context,
    Future<String?> Function() action,
  ) async {
    final message = await action();
    if (message == null || !context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openStorage(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const DownloadStorageManagerSheet(),
    );
  }
}

class _QueueView extends ConsumerWidget {
  const _QueueView({
    required this.groups,
    required this.summary,
    required this.hiddenCount,
  });

  final DownloadGroups groups;
  final DownloadStorageSummary summary;
  final int hiddenCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      children: [
        DownloadStorageMeter(
          summary: summary,
          onManage: () => showModalBottomSheet<void>(
            context: context,
            backgroundColor: context.colors.surface,
            showDragHandle: true,
            isScrollControlled: true,
            builder: (context) => const DownloadStorageManagerSheet(),
          ),
        ),
        if (hiddenCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Container(
              key: const Key('downloads-hidden-notice'),
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: AppRadii.cardRadius,
              ),
              child: Row(
                children: [
                  Icon(AppIcons.lock, size: 18, color: colors.textSecondary),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      '$hiddenCount '
                      '${hiddenCount == 1 ? 'download is' : 'downloads are'} '
                      'hidden by the content filter. Storage totals still '
                      'include them.',
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  TextButton(
                    onPressed: () => context.push('/settings'),
                    child: const Text('Review'),
                  ),
                ],
              ),
            ),
          ),
        if (groups.active.isNotEmpty)
          _Section(
            title: 'Downloading',
            count: groups.active.length,
            tasks: groups.active,
            color: context.colors.primary,
          ),
        if (groups.paused.isNotEmpty)
          _Section(
            title: 'Paused',
            count: groups.paused.length,
            tasks: groups.paused,
            color: context.colors.secondary,
          ),
        if (groups.failed.isNotEmpty)
          _Section(
            title: 'Needs attention',
            count: groups.failed.length,
            tasks: groups.failed,
            color: context.colors.error,
          ),
        if (groups.completed.isNotEmpty)
          _Section(
            title: 'Saved offline',
            count: groups.completed.length,
            tasks: groups.completed,
            color: context.colors.success,
          ),
      ],
    );
  }
}

class _Section extends ConsumerWidget {
  const _Section({
    required this.title,
    required this.count,
    required this.tasks,
    required this.color,
  });

  final String title;
  final int count;
  final List<DownloadTask> tasks;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.lg,
            bottom: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '$count',
                style: context.textTheme.labelMedium?.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        for (final task in tasks)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: DownloadRow(
              task: task,
              onOpen: () => context.push('/read/${task.chapterId}'),
              onTogglePause: () => _run(
                context,
                ref,
                () => toggleDownloadPause(
                  ref.read(downloadManagerProvider),
                  task,
                ),
              ),
              onRetry: () => _run(
                context,
                ref,
                () => retryDownload(ref.read(downloadManagerProvider), task),
              ),
              onRemove: () => _run(
                context,
                ref,
                () => removeDownload(ref.read(downloadManagerProvider), task),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<String?> Function() action,
  ) async {
    final message = await action();
    if (message == null || !context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 76, pose: MascotPose.sleepy),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Nothing downloaded yet',
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Finished downloads will wait for you here, ready for '
              'planes, trains, and blanket forts.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: () => context.go('/home'),
              icon: const Icon(AppIcons.downloadSimple, size: 18),
              label: const Text('Find something to save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 64, pose: MascotPose.sad),
            const SizedBox(height: AppSpacing.md),
            Text(
              "Your downloads couldn't be opened",
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'They are safe on disk. Try opening the queue again.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(AppIcons.arrowClockwise, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
