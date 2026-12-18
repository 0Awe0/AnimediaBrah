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

  /// True once the user has either opened the title or marked a chapter read.
  bool get hasProgress => isStarted || readCount > 0;

  /// True only when real reading or watching history exists and is unfinished.
  ///
  /// Manual read marks never put a title on the home Continue shelf.
  bool get canContinue => isStarted && !isCompleted;

  /// Chapters the user has finished at least once.
  int get readCount =>
      chapters.where((chapter) => chapter.readAt != null).length;

  /// A title is finished only when every chapter is read. Finishing one
  /// chapter of a running series must not retire the whole title.
  bool get isCompleted => chapters.isNotEmpty && readCount == chapters.length;

  /// Reading progress across the whole title, from 0 to 1.
  ///
  /// Finished chapters count fully and the chapter in progress adds its share,
  /// so one finished chapter out of twelve never reads as 100%.
  double get progress {
    if (chapters.isEmpty) {
      return (history?.progress ?? 0).clamp(0.0, 1.0);
    }
    final current = currentChapter;
    final partial = current != null && current.readAt == null
        ? (history?.progress ?? 0).clamp(0.0, 1.0)
        : 0.0;
    return ((readCount + partial) / chapters.length).clamp(0.0, 1.0);
  }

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
  /// Fresh titles start at the beginning and unfinished ones resume where the
  /// user stopped. Once the current chapter is finished, the next one is
  /// offered until the whole title is done.
  Chapter? get resumeChapter {
    if (!isStarted) {
      if (readCount > 0) {
        for (final chapter in chapters) {
          if (chapter.readAt == null) {
            return chapter;
          }
        }
      }
      return firstChapter;
    }
    final current = currentChapter ?? firstChapter;
    if (current == null || current.readAt == null) {
      return current;
    }
    final index = chapters.indexOf(current);
    if (index < 0 || index + 1 >= chapters.length) {
      return current;
    }
    return chapters[index + 1];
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
      if (readCount > 0) {
        return 'Read $readCount of $chapterCount';
      }
      return chapterCountLabel;
    }

    if (chapter.readAt != null) {
      return 'Read $readCount of $chapterCount';
    }

    final verb = entry.type.isVideo ? 'Watching' : 'Reading';
    final percent = ((history?.progress ?? 0) * 100).round();
    return '$verb ${chapter.title} · $percent%';
  }
}
