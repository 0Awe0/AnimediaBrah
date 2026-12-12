import 'content_type.dart';

/// A title saved to the user's library, imported from a page they provided.
class LibraryEntry {
  const LibraryEntry({
    this.id,
    required this.title,
    required this.type,
    required this.sourceUrl,
    this.siteName = '',
    this.coverUrl,
    this.description = '',
    this.author,
    this.isFavorite = false,
    this.isAdult = false,
    this.category,
    this.tags = const [],
    this.lastCheckedAt,
    this.newChapterCount = 0,
    this.addedAt,
    this.updatedAt,
  });

  final int? id;
  final String title;
  final ContentType type;
  final String sourceUrl;
  final String siteName;
  final String? coverUrl;
  final String description;
  final String? author;
  final bool isFavorite;
  final bool isAdult;
  final String? category;
  final List<String> tags;
  final DateTime? lastCheckedAt;
  final int newChapterCount;
  final DateTime? addedAt;
  final DateTime? updatedAt;

  LibraryEntry copyWith({
    int? id,
    String? title,
    ContentType? type,
    String? sourceUrl,
    String? siteName,
    String? coverUrl,
    String? description,
    String? author,
    bool? isFavorite,
    bool? isAdult,
    String? category,
    List<String>? tags,
    DateTime? lastCheckedAt,
    int? newChapterCount,
    DateTime? addedAt,
    DateTime? updatedAt,
  }) {
    return LibraryEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      siteName: siteName ?? this.siteName,
      coverUrl: coverUrl ?? this.coverUrl,
      description: description ?? this.description,
      author: author ?? this.author,
      isFavorite: isFavorite ?? this.isFavorite,
      isAdult: isAdult ?? this.isAdult,
      category: category ?? this.category,
      tags: tags ?? this.tags,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      newChapterCount: newChapterCount ?? this.newChapterCount,
      addedAt: addedAt ?? this.addedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
