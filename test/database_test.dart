import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/download_task.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => db.close());

  Future<int> addEntry({
    String url = 'https://example.com/story',
    String title = 'Sakura Static',
  }) {
    return db.insertEntry(
      LibraryEntriesCompanion.insert(
        title: title,
        type: ContentType.manga,
        sourceUrl: url,
      ),
    );
  }

  Future<int> addChapter(int libraryId, String title, int position) {
    return db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            libraryId: libraryId,
            title: title,
            position: position,
          ),
        );
  }

  test('creates the library, chapter, history, bookmark, download, and '
      'collection tables', () async {
    expect(db.schemaVersion, 7);

    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    final names = rows.map((row) => row.read<String>('name')).toSet();

    expect(
      names,
      containsAll([
        'library_entries',
        'chapters',
        'history_entries',
        'bookmarks',
        'downloads',
        'collections',
        'collection_entries',
        'activity_days',
        'tracker_links',
      ]),
    );
  });

  test('stores entries and toggles favorites', () async {
    final id = await addEntry();

    var entry = await db.entryById(id);
    expect(entry, isNotNull);
    expect(entry!.title, 'Sakura Static');
    expect(entry.type, ContentType.manga);
    expect(entry.isFavorite, isFalse);
    expect(entry.addedAt, isNotNull);

    await db.setFavorite(id, true);

    entry = await db.entryById(id);
    expect(entry!.isFavorite, isTrue);
    expect(await db.libraryOnce(), hasLength(1));
  });

  test(
    'adds optional chapter thumbnails to an existing version 6 database',
    () async {
      await db.close();
      db = AppDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute('''
            CREATE TABLE chapters (
              id INTEGER PRIMARY KEY, library_id INTEGER NOT NULL,
              title TEXT NOT NULL, number TEXT, url TEXT,
              position INTEGER NOT NULL, is_downloaded INTEGER NOT NULL,
              duration_seconds INTEGER, read_at INTEGER
            );
            INSERT INTO chapters (id, library_id, title, position, is_downloaded)
            VALUES (1, 1, 'Chapter 1', 0, 1);
            PRAGMA user_version = 6;
          ''');
          },
        ),
      );

      final chapter = await db.chapterById(1);
      expect(chapter!.thumbnailUrl, isNull);
      expect(chapter.title, 'Chapter 1');
      expect(chapter.isDownloaded, isTrue);
    },
  );

  test('records update checks and clears the new-chapter badge', () async {
    final libraryId = await addEntry();

    await db.recordUpdateCheck(
      libraryId,
      checkedAt: DateTime(2026, 2, 3, 4, 5),
      newChapterCount: 2,
    );

    var entry = await db.entryById(libraryId);
    expect(entry!.lastCheckedAt, DateTime(2026, 2, 3, 4, 5));
    expect(entry.newChapterCount, 2);

    await db.markUpdatesSeen(libraryId);

    entry = await db.entryById(libraryId);
    expect(entry!.lastCheckedAt, DateTime(2026, 2, 3, 4, 5));
    expect(entry.newChapterCount, 0);
  });

  test('keeps chapter ids when the chapter list is refreshed', () async {
    final libraryId = await addEntry();
    await db.replaceChapters(libraryId, [
      ChaptersCompanion.insert(
        libraryId: libraryId,
        title: 'Chapter 1',
        position: 0,
      ),
      ChaptersCompanion.insert(
        libraryId: libraryId,
        title: 'Chapter 2',
        position: 1,
      ),
      ChaptersCompanion.insert(
        libraryId: libraryId,
        title: 'Chapter 3',
        position: 2,
      ),
    ]);

    final first = await db.chaptersFor(libraryId);
    expect(first.map((c) => c.position), [0, 1, 2]);

    await db.recordProgress(
      libraryId: libraryId,
      chapterId: first[1].id,
      progress: 0.5,
    );

    await db.replaceChapters(libraryId, [
      ChaptersCompanion.insert(
        libraryId: libraryId,
        title: 'Chapter 1',
        position: 0,
      ),
      ChaptersCompanion.insert(
        libraryId: libraryId,
        title: 'Chapter 2',
        position: 1,
      ),
      ChaptersCompanion.insert(
        libraryId: libraryId,
        title: 'Chapter 3',
        position: 2,
      ),
    ]);

    final refreshed = await db.chaptersFor(libraryId);
    expect(refreshed.map((c) => c.id), first.map((c) => c.id));

    final history = await db.latestHistoryFor(libraryId);
    expect(history, isNotNull);
    expect(history!.progress, 0.5);
  });

  test('upserts progress and marks completed chapters as read', () async {
    final libraryId = await addEntry();
    final chapterId = await addChapter(libraryId, 'Chapter 1', 0);

    await db.recordProgress(
      libraryId: libraryId,
      chapterId: chapterId,
      progress: 0.32,
    );

    var history = await db.latestHistoryFor(libraryId);
    var chapter = (await db.chaptersFor(libraryId)).single;
    expect(history!.progress, 0.32);
    expect(history.completed, isFalse);
    expect(chapter.readAt, isNull);

    await db.recordProgress(
      libraryId: libraryId,
      chapterId: chapterId,
      progress: 1,
      completed: true,
    );

    history = await db.latestHistoryFor(libraryId);
    chapter = (await db.chaptersFor(libraryId)).single;
    expect(history!.progress, 1);
    expect(history.completed, isTrue);
    expect(chapter.readAt, isNotNull);
    expect(await db.watchActivityDays().first, hasLength(1));

    final continueRow = (await db.watchContinue().first).single;
    expect(continueRow.entry.id, libraryId);
    expect(continueRow.chapter!.id, chapterId);
    expect(continueRow.history.progress, 1);
  });

  test('deleting an entry cascades chapters and history', () async {
    final libraryId = await addEntry();
    final chapterId = await addChapter(libraryId, 'Chapter 1', 0);
    await db.recordProgress(
      libraryId: libraryId,
      chapterId: chapterId,
      progress: 0.8,
    );
    await db.insertDownload(
      DownloadsCompanion.insert(
        libraryId: libraryId,
        chapterId: chapterId,
        entryTitle: 'Sakura Static',
        chapterTitle: 'Chapter 1',
        type: ContentType.manga,
        status: DownloadStatus.queued,
      ),
    );

    await db.deleteEntry(libraryId);

    expect(await db.entryById(libraryId), isNull);
    expect(await db.chaptersFor(libraryId), isEmpty);
    expect(await db.watchHistory().first, isEmpty);
    expect(await db.watchContinue().first, isEmpty);
    expect(await db.downloadsOnce(), isEmpty);
  });

  test('removes single history rows and clears all history', () async {
    final libraryId = await addEntry();
    final chapterId = await addChapter(libraryId, 'Chapter 1', 0);
    final secondChapterId = await addChapter(libraryId, 'Chapter 2', 1);

    await db.recordProgress(
      libraryId: libraryId,
      chapterId: chapterId,
      progress: 0.4,
    );
    await db.recordProgress(
      libraryId: libraryId,
      chapterId: secondChapterId,
      progress: 0.9,
      completed: true,
    );
    expect(await db.watchHistory().first, hasLength(2));

    await db.deleteHistoryEntry(libraryId, chapterId);
    final remaining = await db.watchHistory().first;
    expect(remaining, hasLength(1));
    expect(remaining.single.chapterId, secondChapterId);
    final afterDelete = await db.chaptersFor(libraryId);
    expect(afterDelete.first.readAt, isNull);
    expect(afterDelete.last.readAt, isNotNull);

    await db.clearAllHistory();
    expect(await db.watchHistory().first, isEmpty);
    expect(await db.watchActivityDays().first, isEmpty);
    final afterClear = await db.chaptersFor(libraryId);
    expect(afterClear.first.readAt, isNull);
    expect(afterClear.last.readAt, isNotNull);
  });

  test('manual read marks stay separate from history', () async {
    final libraryId = await addEntry();
    final firstId = await addChapter(libraryId, 'Chapter 1', 0);
    final secondId = await addChapter(libraryId, 'Chapter 2', 1);

    await db.setChaptersCompleted(libraryId, {firstId}, completed: true);
    var chapters = await db.chaptersFor(libraryId);
    expect(chapters.first.readAt, isNotNull);
    expect(chapters.last.readAt, isNull);
    expect(await db.watchHistory().first, isEmpty);
    expect(await db.watchContinue().first, isEmpty);
    expect(await db.watchActivityDays().first, isEmpty);

    await db.recordProgress(
      libraryId: libraryId,
      chapterId: secondId,
      progress: 1,
      completed: true,
    );
    expect(await db.watchHistory().first, hasLength(1));

    await db.setChaptersCompleted(libraryId, {secondId}, completed: false);
    chapters = await db.chaptersFor(libraryId);
    expect(chapters.last.readAt, isNull);
    expect(await db.latestHistoryFor(libraryId), isNotNull);

    await db.clearAllHistory();
    chapters = await db.chaptersFor(libraryId);
    expect(chapters.first.readAt, isNotNull);
    expect(await db.watchHistory().first, isEmpty);
  });

  test('creates collections and tracks their titles', () async {
    final libraryId = await addEntry();
    final collectionId = await db.insertCollection(
      CollectionsCompanion.insert(name: 'Cozy reads'),
    );

    await db.addToCollection(collectionId, libraryId);

    var collections = await db.watchCollections().first;
    expect(collections, hasLength(1));
    expect(collections.single.collection.name, 'Cozy reads');
    expect(collections.single.itemCount, 1);

    await db.removeFromCollection(collectionId, libraryId);
    collections = await db.watchCollections().first;
    expect(collections.single.itemCount, 0);

    await db.addToCollection(collectionId, libraryId);
    await db.deleteEntry(libraryId);
    expect(await db.watchCollectionMemberships().first, isEmpty);

    await db.deleteCollection(collectionId);
    expect(await db.watchCollections().first, isEmpty);
  });

  test('rejects two collections with the same name', () async {
    await db.insertCollection(CollectionsCompanion.insert(name: 'Watchlist'));

    await expectLater(
      db.insertCollection(CollectionsCompanion.insert(name: 'Watchlist')),
      throwsA(isA<Exception>()),
    );
  });

  test('queues, claims, and resets downloads safely', () async {
    final libraryId = await addEntry();
    final chapterId = await addChapter(libraryId, 'Chapter 1', 0);
    final id = await db.insertDownload(
      DownloadsCompanion.insert(
        libraryId: libraryId,
        chapterId: chapterId,
        entryTitle: 'Sakura Static',
        chapterTitle: 'Chapter 1',
        type: ContentType.manga,
        status: DownloadStatus.queued,
      ),
    );

    final queued = await db.nextQueuedDownload();
    expect(queued!.id, id);

    expect(await db.claimDownload(id), isTrue);
    expect(await db.claimDownload(id), isFalse);

    var row = await db.downloadById(id);
    expect(row!.status, DownloadStatus.downloading);

    await db.updateDownload(
      id,
      const DownloadsCompanion(
        progress: Value(0.4),
        bytesDownloaded: Value(4096),
      ),
    );
    row = await db.downloadById(id);
    expect(row!.progress, 0.4);
    expect(row.bytesDownloaded, 4096);

    await db.resetInterruptedDownloads();
    row = await db.downloadById(id);
    expect(row!.status, DownloadStatus.queued);

    await db.deleteDownload(id);
    expect(await db.downloadById(id), isNull);
  });
}
