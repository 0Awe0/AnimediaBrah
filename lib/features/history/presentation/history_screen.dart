import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/widgets/app_logo.dart';
import '../../library/presentation/library_providers.dart';
import '../domain/history_item.dart';
import 'history_providers.dart';
import 'widgets/history_row.dart';

/// Everything the user has opened, grouped into friendly days.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(historyItemsProvider);
    final items = history.asData?.value ?? const <HistoryItem>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              key: const Key('history-clear-all'),
              tooltip: 'Clear history',
              onPressed: () => _clearAll(context, ref),
              icon: const Icon(AppIcons.trash),
            ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: history.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _HistoryError(
          onRetry: () {
            ref
              ..invalidate(libraryEntriesProvider)
              ..invalidate(libraryChaptersProvider)
              ..invalidate(libraryHistoryProvider);
          },
        ),
        data: (items) =>
            items.isEmpty ? const _EmptyHistory() : _HistoryList(items: items),
      ),
    );
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all history?'),
        content: const Text(
          'Your saved titles and read marks stay. Clearing history only '
          'removes the reading and watching positions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('history-clear-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    try {
      await ref.read(libraryRepositoryProvider).clearAllHistory();
      if (context.mounted) {
        _message(context, 'History cleared.');
      }
    } catch (_) {
      if (context.mounted) {
        _message(context, "Couldn't clear history. Try again.");
      }
    }
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _HistoryList extends ConsumerWidget {
  const _HistoryList({required this.items});

  final List<HistoryItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = <String, List<HistoryItem>>{};
    for (final item in items) {
      groups.putIfAbsent(historyDayLabel(item.updatedAt), () => []).add(item);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      children: [
        Text(
          '${items.length} ${items.length == 1 ? 'chapter' : 'chapters'} '
          'across ${touchedTitleCount(items)} '
          '${touchedTitleCount(items) == 1 ? 'title' : 'titles'}',
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        for (final group in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.lg,
              bottom: AppSpacing.xs,
            ),
            child: Text(
              group.key,
              style: context.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          for (final item in group.value)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: HistoryRow(
                item: item,
                onOpen: () => context.push('/read/${item.chapterId}'),
                onRemove: () => _remove(context, ref, item),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    HistoryItem item,
  ) async {
    try {
      await ref
          .read(libraryRepositoryProvider)
          .deleteHistoryEntry(item.libraryId, item.chapterId);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Removed ${item.chapterLabel} from history.'),
            ),
          );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text("Couldn't update your history.")),
          );
      }
    }
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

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
              'No history yet',
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Chapters and episodes you open will show up here, so you can '
              'find your way back to any story.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: () => context.go('/library'),
              icon: const Icon(AppIcons.books, size: 18),
              label: const Text('Open your library'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.onRetry});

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
            Icon(AppIcons.warningCircle, size: 44, color: colors.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              "History couldn't be opened",
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Your saved positions are still safe. Try again in a moment.',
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
