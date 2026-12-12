import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../domain/entities/collection.dart';

/// Every collection shelf, oldest first.
final collectionsProvider = StreamProvider<List<Collection>>((ref) {
  return ref.watch(collectionRepositoryProvider).watchCollections();
});

/// Every collection-to-title link.
final collectionMembershipsProvider =
    StreamProvider<List<CollectionMembership>>((ref) {
      return ref.watch(collectionRepositoryProvider).watchMemberships();
    });

/// Membership lookup keyed by library title id.
final collectionsByEntryProvider = Provider<Map<int, Set<int>>>((ref) {
  final memberships =
      ref.watch(collectionMembershipsProvider).asData?.value ??
      const <CollectionMembership>[];
  final byEntry = <int, Set<int>>{};
  for (final membership in memberships) {
    byEntry
        .putIfAbsent(membership.libraryId, () => <int>{})
        .add(membership.collectionId);
  }
  return {
    for (final entry in byEntry.entries)
      entry.key: Set.unmodifiable(entry.value),
  };
});

/// The collections a single title belongs to.
final collectionsForEntryProvider = Provider.family<List<Collection>, int>((
  ref,
  libraryId,
) {
  final collections =
      ref.watch(collectionsProvider).asData?.value ?? const <Collection>[];
  final ids = ref.watch(collectionsByEntryProvider)[libraryId];
  if (ids == null || ids.isEmpty) {
    return const [];
  }
  return [
    for (final collection in collections)
      if (collection.id != null && ids.contains(collection.id)) collection,
  ];
});
