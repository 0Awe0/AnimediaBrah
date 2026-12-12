import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/collection.dart';
import 'collection_actions.dart';
import 'collection_providers.dart';
import 'widgets/collection_card.dart';

/// All collection shelves, with quick creation and cleanup.
class CollectionsScreen extends ConsumerWidget {
  const CollectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collections = ref.watch(collectionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Collections'),
        actions: [
          IconButton(
            key: const Key('collections-create'),
            tooltip: 'New collection',
            onPressed: () => showCreateCollectionDialog(context, ref),
            icon: const Icon(AppIcons.plus),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: collections.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _CollectionsError(
          onRetry: () => ref.invalidate(collectionsProvider),
        ),
        data: (items) => items.isEmpty
            ? _EmptyCollections(
                onCreate: () => showCreateCollectionDialog(context, ref),
              )
            : _CollectionList(collections: items),
      ),
    );
  }
}

class _CollectionList extends ConsumerWidget {
  const _CollectionList({required this.collections});

  final List<Collection> collections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      children: [
        Text(
          'Shelves for reading lists, watchlists, and cozy favorites.',
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 380,
            mainAxisExtent: 108,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
          ),
          itemCount: collections.length,
          itemBuilder: (context, index) {
            final collection = collections[index];
            return CollectionCard(
              key: Key('collection-card-${collection.id}'),
              collection: collection,
              onTap: () => context.push('/collections/${collection.id}'),
              onMenu: () => _openMenu(context, ref, collection),
            );
          },
        ),
      ],
    );
  }

  Future<void> _openMenu(
    BuildContext context,
    WidgetRef ref,
    Collection collection,
  ) async {
    final colors = context.colors;
    final delete = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: colors.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(AppIcons.trash, color: colors.error),
              title: Text(
                'Delete collection',
                style: TextStyle(color: colors.error),
              ),
              onTap: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
    if (delete != true || !context.mounted) {
      return;
    }
    await _delete(context, ref, collection);
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Collection collection,
  ) async {
    await deleteCollectionWithConfirm(context, ref, collection);
  }
}

class _EmptyCollections extends StatelessWidget {
  const _EmptyCollections({required this.onCreate});

  final VoidCallback onCreate;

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
              'No collections yet',
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Make a reading list, a watchlist, or a little shelf for '
              'rainy-day favorites.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              key: const Key('collections-empty-create'),
              onPressed: onCreate,
              icon: const Icon(AppIcons.plus, size: 18),
              label: const Text('Create a collection'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CollectionsError extends StatelessWidget {
  const _CollectionsError({required this.onRetry});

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
              "Collections couldn't be opened",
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
