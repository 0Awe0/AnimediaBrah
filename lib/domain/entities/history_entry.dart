import 'chapter.dart';
import 'library_entry.dart';

/// Where the user stopped in a chapter. [progress] runs from 0 to 1.
class HistoryEntry {
  const HistoryEntry({
    required this.libraryId,
    required this.chapterId,
    required this.progress,
    required this.completed,
    required this.updatedAt,
  });

  final int libraryId;
  final int chapterId;
  final double progress;
  final bool completed;
  final DateTime updatedAt;
}

/// A library entry plus its most recent chapter, for the Continue row.
class ContinueEntry {
  const ContinueEntry({
    required this.entry,
    required this.progress,
    required this.updatedAt,
    this.chapter,
  });

  final LibraryEntry entry;
  final Chapter? chapter;
  final double progress;
  final DateTime updatedAt;
}
