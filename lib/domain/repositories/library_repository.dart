import '../entities/bookmark.dart';
import '../entities/chapter.dart';
import '../entities/content_type.dart';
import '../entities/history_entry.dart';
import '../entities/library_entry.dart';

/// Persistence contract for library entries, chapters, and progress.
///
/// The presentation layer talks to this interface so the local database can be
/// swapped for a fake in tests and for backups later.
abstract interface class LibraryRepository {
  Stream<List<LibraryEntry>> watchLibrary();

  Future<List<LibraryEntry>> libraryOnce();

  Future<LibraryEntry?> findEntry(int id);

  Future<LibraryEntry?> findEntryByUrl(String url);

  /// Inserts a new entry or updates the one with the same id or source URL.
  /// Returns the database id.
  Future<int> saveEntry(LibraryEntry entry);

  Future<void> deleteEntry(int id);

  Future<void> setFavorite(int id, bool favorite);

  Future<void> setAdult(int id, bool adult);

  /// Changes the reader or player used for a saved title.
  Future<void> updateEntryType(int id, ContentType type);

  /// Stores the latest update-check result for a title.
  Future<void> recordUpdateCheck(
    int libraryId, {
    required DateTime checkedAt,
    required int newChapterCount,
  });

  /// Clears the new-chapter badge once the user opens the title.
  Future<void> markUpdatesSeen(int libraryId);

  Stream<List<Chapter>> watchChapters(int libraryId);

  /// Every chapter in the library, for overview counts and offline badges.
  Stream<List<Chapter>> watchAllChapters();

  Future<List<Chapter>> chaptersFor(int libraryId);

  Future<Chapter?> findChapter(int chapterId);

  /// Replaces the chapter list, keeping ids for unchanged positions.
  Future<void> replaceChapters(int libraryId, List<ChapterDraft> chapters);

  /// Adds newly discovered chapters without removing saved chapters or moving
  /// their progress. Returns the chapters that were added.
  Future<List<ChapterDraft>> mergeChapters(
    int libraryId,
    List<ChapterDraft> chapters,
  );

  Future<void> setChapterDownloaded(int chapterId, bool downloaded);

  Future<void> setChaptersCompleted(
    int libraryId,
    Set<int> chapterIds, {
    required bool completed,
  });

  Future<void> saveProgress({
    required int libraryId,
    required int chapterId,
    required double progress,
    bool completed = false,
  });

  Stream<List<HistoryEntry>> watchHistory();

  Stream<List<ContinueEntry>> watchContinue();

  Future<HistoryEntry?> latestHistoryFor(int libraryId);

  Future<HistoryEntry?> historyForChapter(int libraryId, int chapterId);

  Future<void> clearHistoryFor(int libraryId);

  /// Removes one chapter from the history list.
  Future<void> deleteHistoryEntry(int libraryId, int chapterId);

  /// Clears the whole reading and watching history.
  Future<void> clearAllHistory();

  Stream<List<Bookmark>> watchBookmarks(int libraryId);

  Future<List<Bookmark>> bookmarksFor(int libraryId);

  Future<void> addBookmark(BookmarkDraft bookmark);

  Future<void> deleteBookmark(int id);
}
