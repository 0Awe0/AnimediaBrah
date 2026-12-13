import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/bookmark.dart';
import '../../domain/entities/chapter.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/history_entry.dart';
import '../../domain/entities/library_entry.dart';
import '../../domain/repositories/library_repository.dart';

/// Drift-backed implementation of [LibraryRepository].
class DriftLibraryRepository implements LibraryRepository {
  DriftLibraryRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<LibraryEntry>> watchLibrary() {
    return _db.watchLibrary().map(
      (rows) => [for (final row in rows) _toEntry(row)],
    );
  }

  @override
  Future<List<LibraryEntry>> libraryOnce() async {
    final rows = await _db.libraryOnce();
    return [for (final row in rows) _toEntry(row)];
  }

  @override
  Future<LibraryEntry?> findEntry(int id) async {
    final row = await _db.entryById(id);
    return row == null ? null : _toEntry(row);
  }

  @override
  Future<LibraryEntry?> findEntryByUrl(String url) async {
    final row = await _db.entryByUrl(url);
    return row == null ? null : _toEntry(row);
  }

  @override
  Future<int> saveEntry(LibraryEntry entry) async {
    final existing = entry.id != null
        ? await _db.entryById(entry.id!)
        : await _db.entryByUrl(entry.sourceUrl);

    final now = DateTime.now();
    final preserveUserFields = existing != null && entry.id == null;

    final companion = LibraryEntriesCompanion(
      title: Value(entry.title),
      type: Value(entry.type),
      sourceUrl: Value(entry.sourceUrl),
      siteName: Value(entry.siteName),
      coverUrl: Value(entry.coverUrl),
      description: Value(entry.description),
      author: Value(entry.author),
      isFavorite: Value(
        preserveUserFields ? existing.isFavorite : entry.isFavorite,
      ),
      isAdult: Value(preserveUserFields ? existing.isAdult : entry.isAdult),
      category: Value(preserveUserFields ? existing.category : entry.category),
      tags: Value(preserveUserFields ? existing.tags : jsonEncode(entry.tags)),
      lastCheckedAt: Value(
        preserveUserFields ? existing.lastCheckedAt : entry.lastCheckedAt,
      ),
      newChapterCount: Value(
        preserveUserFields ? existing.newChapterCount : entry.newChapterCount,
      ),
      addedAt: Value(existing?.addedAt ?? entry.addedAt ?? now),
      updatedAt: Value(now),
    );

    if (existing != null) {
      await _db.updateEntry(existing.id, companion);
      return existing.id;
    }

    return _db.insertEntry(companion);
  }

  @override
  Future<void> deleteEntry(int id) => _db.deleteEntry(id);

  @override
  Future<void> setFavorite(int id, bool favorite) =>
      _db.setFavorite(id, favorite);

  @override
  Future<void> updateEntryType(int id, ContentType type) async {
    final existing = await _db.entryById(id);
    if (existing == null) {
      return;
    }
    await _db.updateEntry(
      id,
      LibraryEntriesCompanion(
        type: Value(type),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> recordUpdateCheck(
    int libraryId, {
    required DateTime checkedAt,
    required int newChapterCount,
  }) {
    return _db.recordUpdateCheck(
      libraryId,
      checkedAt: checkedAt,
      newChapterCount: newChapterCount,
    );
  }

  @override
  Future<void> markUpdatesSeen(int libraryId) => _db.markUpdatesSeen(libraryId);

  @override
  Stream<List<Chapter>> watchChapters(int libraryId) {
    return _db
        .watchChapters(libraryId)
        .map((rows) => [for (final row in rows) _toChapter(row)]);
  }

  @override
  Stream<List<Chapter>> watchAllChapters() {
    return _db.watchAllChapters().map(
      (rows) => [for (final row in rows) _toChapter(row)],
    );
  }

  @override
  Future<List<Chapter>> chaptersFor(int libraryId) async {
    final rows = await _db.chaptersFor(libraryId);
    return [for (final row in rows) _toChapter(row)];
  }

  @override
  Future<Chapter?> findChapter(int chapterId) async {
    final row = await _db.chapterById(chapterId);
    return row == null ? null : _toChapter(row);
  }

  @override
  Future<void> replaceChapters(int libraryId, List<ChapterDraft> chapters) {
    final companions = [
      for (var position = 0; position < chapters.length; position++)
        ChaptersCompanion.insert(
          libraryId: libraryId,
          title: chapters[position].title,
          position: position,
          number: Value(chapters[position].number),
          url: Value(chapters[position].url),
          thumbnailUrl: Value(chapters[position].thumbnailUrl),
          durationSeconds: Value(chapters[position].durationSeconds),
        ),
    ];

    return _db.replaceChapters(libraryId, companions);
  }

  @override
  Future<List<ChapterDraft>> mergeChapters(
    int libraryId,
    List<ChapterDraft> chapters,
  ) => _db.transaction(() async {
    final existing = await _db.chaptersFor(libraryId);
    final incomingUrls = chapters
        .map((chapter) => chapter.url)
        .nonNulls
        .toSet();
    final knownByUrl = {
      for (final chapter in existing)
        if (chapter.url != null) chapter.url!: chapter,
    };
    final movedChapters = <(String?, String), ChapterRow>{};
    for (final chapter in existing) {
      if (!incomingUrls.contains(chapter.url)) {
        movedChapters[(chapter.number, chapter.title.trim().toLowerCase())] =
            chapter;
      }
    }

    final added = <ChapterDraft>[];
    var position = existing.isEmpty ? 0 : existing.last.position + 1;
    for (final draft in chapters) {
      final url = draft.url;
      final known = knownByUrl[url];
      final thumbnail = draft.thumbnailUrl;
      if (known != null) {
        if (thumbnail != null && thumbnail != known.thumbnailUrl) {
          await (_db.update(_db.chapters)
                ..where((row) => row.id.equals(known.id)))
              .write(ChaptersCompanion(thumbnailUrl: Value(thumbnail)));
          knownByUrl[url!] = known.copyWith(thumbnailUrl: Value(thumbnail));
        }
        continue;
      }
      final key = (draft.number, draft.title.trim().toLowerCase());
      final moved = movedChapters.remove(key);
      if (moved != null) {
        if (url != null || thumbnail != null) {
          await (_db.update(
            _db.chapters,
          )..where((row) => row.id.equals(moved.id))).write(
            ChaptersCompanion(
              url: url == null ? const Value.absent() : Value(url),
              thumbnailUrl: thumbnail == null
                  ? const Value.absent()
                  : Value(thumbnail),
            ),
          );
          if (url != null) {
            knownByUrl[url] = moved.copyWith(
              url: Value(url),
              thumbnailUrl: Value(thumbnail ?? moved.thumbnailUrl),
            );
          }
        }
        continue;
      }

      final row = await _db
          .into(_db.chapters)
          .insertReturning(
            ChaptersCompanion.insert(
              libraryId: libraryId,
              title: draft.title,
              position: position++,
              number: Value(draft.number),
              url: Value(url),
              thumbnailUrl: Value(thumbnail),
              durationSeconds: Value(draft.durationSeconds),
            ),
          );
      if (url != null) {
        knownByUrl[url] = row;
      } else {
        movedChapters[key] = row;
      }
      added.add(draft);
    }
    return added;
  });

  @override
  Future<void> setChapterDownloaded(int chapterId, bool downloaded) =>
      _db.setChapterDownloaded(chapterId, downloaded);

  @override
  Future<void> setChaptersCompleted(
    int libraryId,
    Set<int> chapterIds, {
    required bool completed,
  }) => _db.setChaptersCompleted(libraryId, chapterIds, completed: completed);

  @override
  Future<void> saveProgress({
    required int libraryId,
    required int chapterId,
    required double progress,
    bool completed = false,
  }) {
    return _db.recordProgress(
      libraryId: libraryId,
      chapterId: chapterId,
      progress: progress,
      completed: completed,
    );
  }

  @override
  Stream<List<HistoryEntry>> watchHistory() {
    return _db.watchHistory().map(
      (rows) => [for (final row in rows) _toHistory(row)],
    );
  }

  @override
  Stream<List<ContinueEntry>> watchContinue() {
    return _db.watchContinue().map(
      (rows) => [
        for (final row in rows)
          ContinueEntry(
            entry: _toEntry(row.entry),
            chapter: row.chapter == null ? null : _toChapter(row.chapter!),
            progress: row.history.progress,
            updatedAt: row.history.updatedAt,
          ),
      ],
    );
  }

  @override
  Future<HistoryEntry?> latestHistoryFor(int libraryId) async {
    final row = await _db.latestHistoryFor(libraryId);
    return row == null ? null : _toHistory(row);
  }

  @override
  Future<void> setAdult(int id, bool adult) => _db.setAdult(id, adult);

  @override
  Future<HistoryEntry?> historyForChapter(int libraryId, int chapterId) async {
    final row = await _db.historyForChapter(libraryId, chapterId);
    return row == null ? null : _toHistory(row);
  }

  @override
  Future<void> clearHistoryFor(int libraryId) => _db.clearHistoryFor(libraryId);

  @override
  Future<void> deleteHistoryEntry(int libraryId, int chapterId) =>
      _db.deleteHistoryEntry(libraryId, chapterId);

  @override
  Future<void> clearAllHistory() => _db.clearAllHistory();

  @override
  Stream<List<Bookmark>> watchBookmarks(int libraryId) {
    return _db
        .watchBookmarks(libraryId)
        .map((rows) => [for (final row in rows) _toBookmark(row)]);
  }

  @override
  Future<List<Bookmark>> bookmarksFor(int libraryId) async {
    final rows = await _db.bookmarksFor(libraryId);
    return [for (final row in rows) _toBookmark(row)];
  }

  @override
  Future<void> addBookmark(BookmarkDraft bookmark) {
    return _db.addBookmark(
      libraryId: bookmark.libraryId,
      chapterId: bookmark.chapterId,
      progress: bookmark.progress,
      preview: bookmark.preview,
    );
  }

  @override
  Future<void> deleteBookmark(int id) => _db.deleteBookmark(id);

  LibraryEntry _toEntry(LibraryEntryRow row) {
    return LibraryEntry(
      id: row.id,
      title: row.title,
      type: row.type,
      sourceUrl: row.sourceUrl,
      siteName: row.siteName,
      coverUrl: row.coverUrl,
      description: row.description,
      author: row.author,
      isFavorite: row.isFavorite,
      isAdult: row.isAdult,
      category: row.category,
      tags: _decodeTags(row.tags),
      lastCheckedAt: row.lastCheckedAt,
      newChapterCount: row.newChapterCount,
      addedAt: row.addedAt,
      updatedAt: row.updatedAt,
    );
  }

  Chapter _toChapter(ChapterRow row) {
    return Chapter(
      id: row.id,
      libraryId: row.libraryId,
      title: row.title,
      position: row.position,
      number: row.number,
      url: row.url,
      isDownloaded: row.isDownloaded,
      durationSeconds: row.durationSeconds,
      readAt: row.readAt,
      thumbnailUrl: row.thumbnailUrl,
    );
  }

  HistoryEntry _toHistory(HistoryEntryRow row) {
    return HistoryEntry(
      libraryId: row.libraryId,
      chapterId: row.chapterId,
      progress: row.progress,
      completed: row.completed,
      updatedAt: row.updatedAt,
    );
  }

  Bookmark _toBookmark(BookmarkRow row) {
    return Bookmark(
      id: row.id,
      libraryId: row.libraryId,
      chapterId: row.chapterId,
      progress: row.progress,
      preview: row.preview,
      createdAt: row.createdAt,
    );
  }

  List<String> _decodeTags(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toList(growable: false);
      }
    } on FormatException {
      // Corrupt tags should never block the library from loading.
    }
    return const [];
  }
}
