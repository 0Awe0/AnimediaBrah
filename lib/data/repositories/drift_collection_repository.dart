import '../../core/database/app_database.dart';
import '../../domain/entities/collection.dart';
import '../../domain/repositories/collection_repository.dart';

/// Drift-backed collection shelves.
class DriftCollectionRepository implements CollectionRepository {
  DriftCollectionRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Collection>> watchCollections() {
    return _db.watchCollections().map(
      (rows) => [for (final row in rows) _toCollection(row)],
    );
  }

  @override
  Future<List<Collection>> collectionsOnce() async {
    final rows = await _db.collectionsOnce();
    return [for (final row in rows) _toCollection(row)];
  }

  @override
  Stream<List<CollectionMembership>> watchMemberships() {
    return _db.watchCollectionMemberships().map(
      (rows) => [for (final row in rows) _toMembership(row)],
    );
  }

  @override
  Future<int> create(String name) {
    return _db.insertCollection(CollectionsCompanion.insert(name: name.trim()));
  }

  @override
  Future<void> delete(int id) => _db.deleteCollection(id);

  @override
  Future<void> addEntry(int collectionId, int libraryId) {
    return _db.addToCollection(collectionId, libraryId);
  }

  @override
  Future<void> removeEntry(int collectionId, int libraryId) {
    return _db.removeFromCollection(collectionId, libraryId);
  }

  Collection _toCollection(CollectionWithCount row) {
    final record = row.collection;
    return Collection(
      id: record.id,
      name: record.name,
      description: record.description,
      itemCount: row.itemCount,
      createdAt: record.createdAt,
      updatedAt: record.updatedAt,
    );
  }

  CollectionMembership _toMembership(CollectionMembershipRow row) {
    return CollectionMembership(
      collectionId: row.collectionId,
      libraryId: row.libraryId,
      addedAt: row.addedAt,
    );
  }
}
