import 'package:material_ui/material_ui.dart';

/// A saved place in a chapter.
@immutable
class Bookmark {
  const Bookmark({
    this.id,
    required this.libraryId,
    required this.chapterId,
    required this.progress,
    this.preview = '',
    this.createdAt,
  });

  final int? id;
  final int libraryId;
  final int chapterId;

  /// 0 to 1 through the chapter.
  final double progress;

  /// A short line of context shown in the bookmark list.
  final String preview;

  final DateTime? createdAt;
}

/// A new bookmark before it has been saved.
@immutable
class BookmarkDraft {
  const BookmarkDraft({
    required this.libraryId,
    required this.chapterId,
    required this.progress,
    this.preview = '',
  });

  final int libraryId;
  final int chapterId;
  final double progress;
  final String preview;
}
