import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/history_entry.dart';
import '../../../domain/entities/library_entry.dart';

/// One library title joined with its chapter list and latest reading progress.
///
/// The library screen reads [LibraryItem]s rather than raw entries so cards can
/// show offline and progress badges without extra database calls.
class LibraryItem {
  const LibraryItem({
    required this.entry,
    this.chapters = const [],
    this.history,
  });

  final LibraryEntry entry;
  final List<Chapter> chapters;
  final HistoryEntry? history;

  int get id => entry.id ?? -1;

  int get chapterCount => chapters.length;

  int get downloadedCount =>
      chapters.where((chapter) => chapter.isDownloaded).length;

  bool get hasDownloads => downloadedCount > 0;

  /// Chapters discovered by the latest update check and not opened yet.
  int get newChapterCount => entry.newChapterCount;

  bool get hasUpdates => newChapterCount > 0;

  bool get isFavorite => entry.isFavorite;

  bool get isStarted => history != null;

  bool get isCompleted => history?.completed ?? false;

  /// Reading progress from 0 to 1. Never negative or above one.
  double get progress => (history?.progress ?? 0).clamp(0.0, 1.0);

  /// The chapter the user last opened, when it still exists.
  Chapter? get currentChapter {
    final chapterId = history?.chapterId;
    if (chapterId == null) {
      return null;
    }
    for (final chapter in chapters) {
      if (chapter.id == chapterId) {
        return chapter;
      }
    }
    return null;
  }

  Chapter? get nextChapter {
    final current = currentChapter;
    if (current == null) {
      return null;
    }
    final index = chapters.indexOf(current);
    if (index < 0 || index + 1 >= chapters.length) {
      return null;
    }
    return chapters[index + 1];
  }

  Chapter? get firstChapter => chapters.isEmpty ? null : chapters.first;

  /// The best chapter to open from a card.
  ///
  /// Finished titles move to the next unread chapter, while fresh titles start
  /// at the beginning and unfinished ones resume where the user stopped.
  Chapter? get resumeChapter {
    if (!isStarted) {
      return firstChapter;
    }
    if (isCompleted) {
      return nextChapter ?? currentChapter ?? firstChapter;
    }
    return currentChapter ?? firstChapter;
  }

  /// When the title was last touched, used for "recently active" sorting.
  DateTime get activityAt =>
      history?.updatedAt ??
      entry.updatedAt ??
      entry.addedAt ??
      DateTime.fromMillisecondsSinceEpoch(0);

  DateTime get addedAt =>
      entry.addedAt ??
      entry.updatedAt ??
      DateTime.fromMillisecondsSinceEpoch(0);

  String get typeLabel => entry.type.label;

  /// Friendly chapter count, e.g. "12 chapters" or "1 chapter".
  String get chapterCountLabel =>
      chapterCount == 1 ? '1 chapter' : '$chapterCount chapters';

  /// The line of status text under a card title.
  String get statusLabel {
    if (chapterCount == 0) {
      return 'No chapters yet';
    }
    if (isCompleted) {
      return 'Finished · $chapterCountLabel';
    }

    final chapter = currentChapter;
    if (chapter == null) {
      return chapterCountLabel;
    }

    final verb = entry.type.isVideo ? 'Watching' : 'Reading';
    final percent = (progress * 100).round();
    return '$verb ${chapter.title} · $percent%';
  }
}
