/// A user-made shelf, reading list, or watchlist.
class Collection {
  const Collection({
    this.id,
    required this.name,
    this.description = '',
    this.itemCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final String name;
  final String description;
  final int itemCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get countLabel => itemCount == 1 ? '1 title' : '$itemCount titles';

  Collection copyWith({
    int? id,
    String? name,
    String? description,
    int? itemCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Collection(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      itemCount: itemCount ?? this.itemCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// One title on a collection shelf.
class CollectionMembership {
  const CollectionMembership({
    required this.collectionId,
    required this.libraryId,
    this.addedAt,
  });

  final int collectionId;
  final int libraryId;
  final DateTime? addedAt;
}
