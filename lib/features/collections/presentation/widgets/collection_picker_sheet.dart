import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../collection_actions.dart';
import '../collection_providers.dart';

/// Bottom sheet for putting a library title on one or more collection shelves.
class CollectionPickerSheet extends ConsumerWidget {
  const CollectionPickerSheet({
    super.key,
    required this.libraryId,
    required this.title,
  });

  final int libraryId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final collections =
        ref.watch(collectionsProvider).asData?.value ?? const [];
    final selected = ref.watch(collectionsByEntryProvider)[libraryId] ?? {};

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 560),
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
                    color: colors.secondary.withValues(alpha: 0.16),
                    borderRadius: AppRadii.thumbRadius,
                  ),
                  child: Icon(
                    AppIcons.books,
                    color: colors.secondary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add to collections',
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        maxLines: 1,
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
            if (collections.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Text(
                  'No shelves yet. Make one for your reading list, watchlist, '
                  'or a rainy-day pile.',
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              )
            else ...[
              const SizedBox(height: AppSpacing.xs),
              for (final collection in collections)
                if (collection.id != null)
                  CheckboxListTile(
                    key: ValueKey(
                      'collection-toggle-${collection.id}-$libraryId',
                    ),
                    contentPadding: EdgeInsets.zero,
                    value: selected.contains(collection.id),
                    onChanged: (value) =>
                        _toggle(context, ref, collection.id!, value ?? false),
                    secondary: Icon(AppIcons.folder, color: colors.primary),
                    title: Text(
                      collection.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(collection.countLabel),
                  ),
            ],
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              key: const Key('collection-picker-new'),
              onPressed: () => _create(context, ref),
              icon: const Icon(AppIcons.plus, size: 17),
              label: const Text('New collection'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    int collectionId,
    bool selected,
  ) async {
    try {
      final repository = ref.read(collectionRepositoryProvider);
      if (selected) {
        await repository.addEntry(collectionId, libraryId);
      } else {
        await repository.removeEntry(collectionId, libraryId);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text("Couldn't update that shelf.")),
          );
      }
    }
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final id = await showCreateCollectionDialog(context, ref);
    if (id == null || !context.mounted) {
      return;
    }

    try {
      await ref.read(collectionRepositoryProvider).addEntry(id, libraryId);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text('Added to the new collection.')),
          );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(content: Text("Couldn't add this title.")),
          );
      }
    }
  }
}
