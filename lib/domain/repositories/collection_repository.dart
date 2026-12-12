import '../entities/collection.dart';

/// Persistence contract for user-made shelves.
abstract interface class CollectionRepository {
  Stream<List<Collection>> watchCollections();

  Future<List<Collection>> collectionsOnce();

  Stream<List<CollectionMembership>> watchMemberships();

  Future<int> create(String name);

  Future<void> delete(int id);

  Future<void> addEntry(int collectionId, int libraryId);

  Future<void> removeEntry(int collectionId, int libraryId);
}
