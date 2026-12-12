import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/collection.dart';
import '../../library/domain/library_item.dart';
import '../../library/presentation/library_providers.dart';
import '../../library/presentation/widgets/library_card.dart';
import 'collection_actions.dart';
import 'collection_providers.dart';

/// One shelf, with its saved titles in a poster grid.
class CollectionDetailScreen extends ConsumerWidget {
  const CollectionDetailScreen({super.key, required this.collectionId});

  final int collectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(collectionsProvider);
    final collection = _find(collections.asData?.value ?? const []);
    final memberships =
        ref.watch(collectionMembershipsProvider).asData?.value ?? const [];
    final entryIds = {
      for (final membership in memberships)
        if (membership.collectionId == collectionId) membership.libraryId,
    };
    final overview = ref.watch(libraryOverviewProvider);

    if (collections.isLoading && !collections.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (collection == null) {
      return _MissingCollection(onBack: () => context.pop());
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(collection.name),
        actions: [
          IconButton(
            key: const Key('collection-detail-delete'),
            tooltip: 'Delete collection',
            onPressed: () async {
              final deleted = await deleteCollectionWithConfirm(
                context,
                ref,
                collection,
              );
              if (deleted && context.mounted) {
                context.pop();
              }
            },
            icon: const Icon(AppIcons.trash),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: overview.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _DetailError(
          onRetry: () {
            ref
              ..invalidate(libraryEntriesProvider)
              ..invalidate(libraryChaptersProvider)
              ..invalidate(libraryHistoryProvider);
          },
        ),
        data: (items) {
          final visible = [
            for (final item in items)
              if (entryIds.contains(item.id)) item,
          ];
          return visible.isEmpty
              ? _EmptyCollection(onBrowse: () => context.go('/library'))
              : _CollectionGrid(collection: collection, items: visible);
        },
      ),
    );
  }

  Collection? _find(List<Collection> collections) {
    for (final collection in collections) {
      if (collection.id == collectionId) {
        return collection;
      }
    }
    return null;
  }
}

class _CollectionGrid extends ConsumerWidget {
  const _CollectionGrid({required this.collection, required this.items});

  final Collection collection;
  final List<LibraryItem> items;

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
        Text(
          '${collection.countLabel} on this shelf',
          style: context.textTheme.bodySmall?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 200,
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.sm,
            childAspectRatio:
                0.58 /
                (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1, 2),
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return LibraryCard(
              key: Key('collection-item-${item.id}'),
              item: item,
              onTap: () => _open(context, item),
              onMenu: () => _openMenu(context, ref, item),
            );
          },
        ),
      ],
    );
  }

  void _open(BuildContext context, LibraryItem item) {
    final chapterId = item.resumeChapter?.id;
    if (chapterId == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('This title has no chapters yet.')),
        );
      return;
    }
    context.push('/read/$chapterId');
  }

  Future<void> _openMenu(
    BuildContext context,
    WidgetRef ref,
    LibraryItem item,
  ) async {
    final colors = context.colors;
    final remove = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: colors.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(AppIcons.play, color: colors.primary),
              title: const Text('Open title'),
              onTap: () => Navigator.of(context).pop(false),
            ),
            ListTile(
              leading: Icon(AppIcons.close, color: colors.error),
              title: Text(
                'Remove from this collection',
                style: TextStyle(color: colors.error),
              ),
              onTap: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );

    if (remove == false || !context.mounted) {
      if (remove == false && context.mounted) {
        _open(context, item);
      }
      return;
    }
    if (remove != true) {
      return;
    }

    try {
      await ref
          .read(collectionRepositoryProvider)
          .removeEntry(collection.id!, item.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Removed "${item.entry.title}".')),
          );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text("Couldn't update this shelf.")),
          );
      }
    }
  }
}

class _EmptyCollection extends StatelessWidget {
  const _EmptyCollection({required this.onBrowse});

  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 72, pose: MascotPose.sleepy),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'This shelf is empty',
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Open a title in your library and choose "Add to collections" '
              'to tuck it in here.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onBrowse,
              icon: const Icon(AppIcons.books, size: 18),
              label: const Text('Open your library'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MissingCollection extends StatelessWidget {
  const _MissingCollection({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Collection')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'This collection is gone',
                style: context.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(onPressed: onBack, child: const Text('Go back')),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailError extends StatelessWidget {
  const _DetailError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.warningCircle, size: 44, color: context.colors.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              "This shelf couldn't be opened",
              style: context.textTheme.titleMedium,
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
