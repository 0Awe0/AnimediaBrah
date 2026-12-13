/// A chapter or episode belonging to a [LibraryEntry].
class Chapter {
  const Chapter({
    this.id,
    required this.libraryId,
    required this.title,
    required this.position,
    this.number,
    this.url,
    this.thumbnailUrl,
    this.isDownloaded = false,
    this.durationSeconds,
    this.readAt,
  });

  final int? id;
  final int libraryId;
  final String title;
  final int position;
  final String? number;
  final String? url;
  final String? thumbnailUrl;
  final bool isDownloaded;
  final int? durationSeconds;
  final DateTime? readAt;

  String get displayNumber => number ?? '${position + 1}';
}

/// Fields needed to write a chapter without knowing its database id.
class ChapterDraft {
  const ChapterDraft({
    required this.title,
    this.number,
    this.url,
    this.thumbnailUrl,
    this.durationSeconds,
  });

  final String title;
  final String? number;
  final String? url;
  final String? thumbnailUrl;
  final int? durationSeconds;
}
