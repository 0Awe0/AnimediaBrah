import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/history_entry.dart';
import '../../../domain/entities/library_entry.dart';

/// One chapter the user opened, joined with its title and chapter details.
class HistoryItem {
  const HistoryItem({required this.entry, required this.history, this.chapter});

  final LibraryEntry entry;
  final HistoryEntry history;
  final Chapter? chapter;

  int get libraryId => entry.id ?? history.libraryId;

  int get chapterId => history.chapterId;

  DateTime get updatedAt => history.updatedAt;

  double get progress => history.progress.clamp(0.0, 1.0);

  bool get completed => history.completed;

  bool get canOpen => chapter != null;

  String get chapterLabel => chapter?.title ?? 'Chapter no longer available';

  String get typeLabel => entry.type.label;
}
