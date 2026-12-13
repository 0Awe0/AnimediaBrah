import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

import '../../domain/entities/content_type.dart';
import '../../domain/entities/download_task.dart';
import '../../domain/entities/media_tracker.dart';
import '../storage/app_paths.dart';
import '../utils/calendar_day.dart';

part 'app_database.g.dart';

/// A row in the user's library. One entry maps to a title from a source page.
@DataClassName('LibraryEntryRow')
class LibraryEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 512)();
  TextColumn get type => textEnum<ContentType>()();
  TextColumn get sourceUrl => text().unique()();
  TextColumn get siteName => text().withDefault(const Constant(''))();
  TextColumn get coverUrl => text().nullable()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get author => text().nullable()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isAdult => boolean().withDefault(const Constant(false))();
  TextColumn get category => text().nullable()();
  TextColumn get tags => text().withDefault(const Constant('[]'))();
  DateTimeColumn get lastCheckedAt => dateTime().nullable()();
  IntColumn get newChapterCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// A chapter or episode belonging to a library entry.
@DataClassName('ChapterRow')
class Chapters extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get libraryId =>
      integer().references(LibraryEntries, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get number => text().nullable()();
  TextColumn get url => text().nullable()();
  TextColumn get thumbnailUrl => text().nullable()();
  IntColumn get position => integer()();
  BoolColumn get isDownloaded => boolean().withDefault(const Constant(false))();
  IntColumn get durationSeconds => integer().nullable()();
  DateTimeColumn get readAt => dateTime().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {libraryId, position},
  ];
}

/// Latest reading/watching position for a chapter. One row per chapter.
@DataClassName('HistoryEntryRow')
class HistoryEntries extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get libraryId =>
      integer().references(LibraryEntries, #id, onDelete: KeyAction.cascade)();
  IntColumn get chapterId =>
      integer().references(Chapters, #id, onDelete: KeyAction.cascade)();
  RealColumn get progress => real().withDefault(const Constant(0))();
  BoolColumn get completed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {libraryId, chapterId},
  ];
}

/// One continue-watching/reading candidate: an entry, its latest chapter, and
/// where the user stopped.
typedef ContinueRecord = ({
  LibraryEntryRow entry,
  ChapterRow? chapter,
  HistoryEntryRow history,
});

/// A collection plus how many titles are on its shelf.
typedef CollectionWithCount = ({CollectionRow collection, int itemCount});

/// A saved spot inside a chapter.
@DataClassName('BookmarkRow')
class Bookmarks extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get libraryId =>
      integer().references(LibraryEntries, #id, onDelete: KeyAction.cascade)();
  IntColumn get chapterId =>
      integer().references(Chapters, #id, onDelete: KeyAction.cascade)();
  RealColumn get progress => real().withDefault(const Constant(0))();
  TextColumn get preview => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// A queued or finished offline download.
@DataClassName('DownloadRow')
class Downloads extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get libraryId =>
      integer().references(LibraryEntries, #id, onDelete: KeyAction.cascade)();
  IntColumn get chapterId =>
      integer().references(Chapters, #id, onDelete: KeyAction.cascade)();
  TextColumn get entryTitle => text()();
  TextColumn get chapterTitle => text()();
  TextColumn get type => textEnum<ContentType>()();
  TextColumn get status => textEnum<DownloadStatus>()();
  RealColumn get progress => real().withDefault(const Constant(0))();
  IntColumn get bytesDownloaded => integer().withDefault(const Constant(0))();
  IntColumn get bytesTotal => integer().nullable()();
  TextColumn get directory => text().nullable()();
  TextColumn get error => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {chapterId},
  ];
}

/// A user-made shelf that groups library titles into a reading list.
@DataClassName('CollectionRow')
class Collections extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get description => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {name},
  ];
}

/// Which titles belong to which collection.
@DataClassName('CollectionMembershipRow')
class CollectionEntries extends Table {
  IntColumn get collectionId =>
      integer().references(Collections, #id, onDelete: KeyAction.cascade)();
  IntColumn get libraryId =>
      integer().references(LibraryEntries, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {collectionId, libraryId};
}

class ActivityDays extends Table {
  IntColumn get chapterId =>
      integer().references(Chapters, #id, onDelete: KeyAction.cascade)();
  IntColumn get day => integer()();

  @override
  Set<Column> get primaryKey => {chapterId, day};
}

class TrackerLinks extends Table {
  IntColumn get libraryId =>
      integer().references(LibraryEntries, #id, onDelete: KeyAction.cascade)();
  TextColumn get tracker => textEnum<MediaTracker>()();
  TextColumn get url => text()();

  @override
  Set<Column> get primaryKey => {libraryId, tracker};
}

@DriftDatabase(
  tables: [
    LibraryEntries,
    Chapters,
    HistoryEntries,
    Bookmarks,
    Downloads,
    Collections,
    CollectionEntries,
    ActivityDays,
    TrackerLinks,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  AppDatabase.inDirectory(Directory directory)
    : super(_openConnection(directory));

  static QueryExecutor _openConnection([Directory? profileDirectory]) {
    return LazyDatabase(() async {
      final directory = profileDirectory ?? await appDataDirectory();
      await directory.create(recursive: true);
      final file = File(p.join(directory.path, 'animediabrah.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.createTable(bookmarks);
      }
      if (from < 3) {
        await migrator.createTable(downloads);
      }
      if (from < 4) {
        await migrator.addColumn(libraryEntries, libraryEntries.lastCheckedAt);
        await migrator.addColumn(
          libraryEntries,
          libraryEntries.newChapterCount,
        );
      }
      if (from < 5) {
        await migrator.createTable(collections);
        await migrator.createTable(collectionEntries);
      }
      if (from < 6) {
        await transaction(() async {
          await migrator.createTable(activityDays);
          await migrator.createTable(trackerLinks);
          for (final (table, column, chapter) in [
            ('history_entries', 'updated_at', 'chapter_id'),
            ('chapters', 'read_at', 'id'),
          ]) {
            await customStatement('''
              INSERT OR IGNORE INTO activity_days (chapter_id, day)
              SELECT $chapter,
                CAST(strftime('%s', date($column, 'unixepoch', 'localtime'))
                AS INTEGER) / 86400
              FROM $table WHERE $column IS NOT NULL
            ''');
          }
        });
      }
      if (from < 7) {
        await migrator.addColumn(chapters, chapters.thumbnailUrl);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  // --- library ---------------------------------------------------------------

  Stream<List<LibraryEntryRow>> watchLibrary() {
    return (select(libraryEntries)..orderBy([
          (t) => OrderingTerm.desc(t.updatedAt),
          (t) => OrderingTerm.asc(t.title),
        ]))
        .watch();
  }

  Future<List<LibraryEntryRow>> libraryOnce() =>
      (select(libraryEntries)..orderBy([
            (t) => OrderingTerm.desc(t.updatedAt),
            (t) => OrderingTerm.asc(t.title),
          ]))
          .get();

  Future<LibraryEntryRow?> entryById(int id) {
    return (select(
      libraryEntries,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<LibraryEntryRow?> entryByUrl(String url) {
    return (select(
      libraryEntries,
    )..where((t) => t.sourceUrl.equals(url))).getSingleOrNull();
  }

  Future<int> insertEntry(LibraryEntriesCompanion entry) =>
      into(libraryEntries).insert(entry);

  Future<void> updateEntry(int id, LibraryEntriesCompanion changes) {
    return (update(
      libraryEntries,
    )..where((t) => t.id.equals(id))).write(changes);
  }

  Future<void> setFavorite(int id, bool favorite) {
    return (update(libraryEntries)..where((t) => t.id.equals(id))).write(
      LibraryEntriesCompanion(
        isFavorite: Value(favorite),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Records a check result so the library can badge new chapters.
  Future<void> recordUpdateCheck(
    int id, {
    required DateTime checkedAt,
    required int newChapterCount,
  }) {
    return (update(libraryEntries)..where((t) => t.id.equals(id))).write(
      LibraryEntriesCompanion(
        lastCheckedAt: Value(checkedAt),
        newChapterCount: Value(newChapterCount),
      ),
    );
  }

  /// Clears the new-chapter badge after the user opens the title.
  Future<void> markUpdatesSeen(int id) {
    return (update(libraryEntries)..where((t) => t.id.equals(id))).write(
      const LibraryEntriesCompanion(newChapterCount: Value(0)),
    );
  }

  Future<void> deleteEntry(int id) {
    return (delete(libraryEntries)..where((t) => t.id.equals(id))).go();
  }

  // --- chapters --------------------------------------------------------------

  Stream<List<ChapterRow>> watchChapters(int libraryId) {
    return (select(chapters)
          ..where((t) => t.libraryId.equals(libraryId))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .watch();
  }

  Future<List<ChapterRow>> chaptersFor(int libraryId) {
    return (select(chapters)
          ..where((t) => t.libraryId.equals(libraryId))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get();
  }

  /// Every chapter across the library, ordered by title and position. Library
  /// screens use this to count, badge, and sort without one query per title.
  Stream<List<ChapterRow>> watchAllChapters() {
    return (select(chapters)..orderBy([
          (t) => OrderingTerm.asc(t.libraryId),
          (t) => OrderingTerm.asc(t.position),
        ]))
        .watch();
  }

  Future<ChapterRow?> chapterById(int id) {
    return (select(chapters)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Upserts chapters by position so refresh keeps ids (and therefore reading
  /// history) for chapters that still exist.
  Future<void> replaceChapters(
    int libraryId,
    List<ChaptersCompanion> rows,
  ) async {
    await transaction(() async {
      for (final row in rows) {
        await into(chapters).insert(
          row.copyWith(libraryId: Value(libraryId)),
          onConflict: DoUpdate(
            (old) => ChaptersCompanion(
              title: row.title,
              number: row.number,
              url: row.url,
              thumbnailUrl: row.thumbnailUrl,
              durationSeconds: row.durationSeconds,
            ),
            target: [chapters.libraryId, chapters.position],
          ),
        );
      }

      await (delete(chapters)..where(
            (t) =>
                t.libraryId.equals(libraryId) &
                t.position.isBiggerOrEqualValue(rows.length),
          ))
          .go();
    });
  }

  Future<void> setChapterDownloaded(int chapterId, bool downloaded) {
    return (update(chapters)..where((t) => t.id.equals(chapterId))).write(
      ChaptersCompanion(isDownloaded: Value(downloaded)),
    );
  }

  // --- history ---------------------------------------------------------------

  Stream<List<HistoryEntryRow>> watchHistory() {
    return (select(
      historyEntries,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).watch();
  }

  Future<HistoryEntryRow?> latestHistoryFor(int libraryId) {
    return (select(historyEntries)
          ..where((t) => t.libraryId.equals(libraryId))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<HistoryEntryRow?> historyForChapter(int libraryId, int chapterId) =>
      (select(historyEntries)..where(
            (row) =>
                row.libraryId.equals(libraryId) &
                row.chapterId.equals(chapterId),
          ))
          .getSingleOrNull();

  Future<void> setAdult(int id, bool adult) =>
      (update(libraryEntries)..where((row) => row.id.equals(id))).write(
        LibraryEntriesCompanion(isAdult: Value(adult)),
      );

  Future<void> recordProgress({
    required int libraryId,
    required int chapterId,
    required double progress,
    bool completed = false,
  }) async {
    final now = DateTime.now();
    final clamped = progress.clamp(0.0, 1.0);

    await transaction(() async {
      await into(historyEntries).insert(
        HistoryEntriesCompanion.insert(
          libraryId: libraryId,
          chapterId: chapterId,
          progress: Value(clamped),
          completed: Value(completed),
          updatedAt: Value(now),
        ),
        onConflict: DoUpdate(
          (old) => HistoryEntriesCompanion(
            progress: Value(clamped),
            completed: Value(completed),
            updatedAt: Value(now),
          ),
          target: [historyEntries.libraryId, historyEntries.chapterId],
        ),
      );

      await (update(libraryEntries)..where((t) => t.id.equals(libraryId)))
          .write(LibraryEntriesCompanion(updatedAt: Value(now)));

      await noteActivity(chapterId, calendarDay(now));

      if (completed) {
        await (update(chapters)..where((t) => t.id.equals(chapterId))).write(
          ChaptersCompanion(readAt: Value(now)),
        );
      }
    });
  }

  Future<void> setChaptersCompleted(
    int libraryId,
    Set<int> chapterIds, {
    required bool completed,
  }) => transaction(() async {
    final selected = (await chaptersFor(libraryId))
        .where((chapter) => chapterIds.contains(chapter.id));
    for (final chapter in selected) {
      if (completed && chapter.readAt == null) {
        await recordProgress(
          libraryId: libraryId,
          chapterId: chapter.id,
          progress: 1,
          completed: true,
        );
      } else if (!completed) {
        await (delete(historyEntries)..where(
              (row) =>
                  row.libraryId.equals(libraryId) &
                  row.chapterId.equals(chapter.id) &
                  row.completed,
            ))
            .go();
        if (chapter.readAt != null) {
          await (update(chapters)..where((row) => row.id.equals(chapter.id)))
              .write(const ChaptersCompanion(readAt: Value(null)));
        }
      }
    }
  });

  Stream<List<ContinueRecord>> watchContinue() {
    final query = select(historyEntries).join([
      innerJoin(
        libraryEntries,
        libraryEntries.id.equalsExp(historyEntries.libraryId),
      ),
      leftOuterJoin(chapters, chapters.id.equalsExp(historyEntries.chapterId)),
    ])..orderBy([OrderingTerm.desc(historyEntries.updatedAt)]);

    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            entry: row.readTable(libraryEntries),
            chapter: row.readTableOrNull(chapters),
            history: row.readTable(historyEntries),
          ),
      ],
    );
  }

  Future<void> clearHistoryFor(int libraryId) async {
    await transaction(() async {
      final chapterIds = selectOnly(chapters)
        ..addColumns([chapters.id])
        ..where(chapters.libraryId.equals(libraryId));
      await (delete(
        activityDays,
      )..where((t) => t.chapterId.isInQuery(chapterIds))).go();
      await (delete(
        historyEntries,
      )..where((t) => t.libraryId.equals(libraryId))).go();

      await (update(chapters)..where((t) => t.libraryId.equals(libraryId)))
          .write(const ChaptersCompanion(readAt: Value(null)));
    });
  }

  Future<void> deleteHistoryEntry(int libraryId, int chapterId) async {
    await transaction(() async {
      await (delete(
        activityDays,
      )..where((t) => t.chapterId.equals(chapterId))).go();
      await (delete(historyEntries)..where(
            (t) =>
                t.libraryId.equals(libraryId) & t.chapterId.equals(chapterId),
          ))
          .go();

      await (update(chapters)..where((t) => t.id.equals(chapterId))).write(
        const ChaptersCompanion(readAt: Value(null)),
      );
    });
  }

  Future<void> clearAllHistory() async {
    await transaction(() async {
      await delete(historyEntries).go();
      await delete(activityDays).go();
      await update(chapters)
          .write(const ChaptersCompanion(readAt: Value(null)));
    });
  }

  Future<void> noteActivity(int chapterId, int day) =>
      into(activityDays).insert(
        ActivityDaysCompanion.insert(chapterId: chapterId, day: day),
        mode: InsertMode.insertOrIgnore,
      );

  Stream<List<int>> watchActivityDays() {
    final query = selectOnly(activityDays, distinct: true)
      ..addColumns([activityDays.day])
      ..orderBy([OrderingTerm.asc(activityDays.day)]);
    return query.map((row) => row.read(activityDays.day)!).watch();
  }

  Stream<List<TrackerLink>> watchTrackers(int libraryId) => (select(
    trackerLinks,
  )..where((t) => t.libraryId.equals(libraryId))).watch();

  Future<void> saveTracker(int libraryId, MediaTracker tracker, String url) =>
      into(trackerLinks).insertOnConflictUpdate(
        TrackerLinksCompanion.insert(
          libraryId: libraryId,
          tracker: tracker,
          url: url,
        ),
      );

  Future<void> removeTracker(int libraryId, MediaTracker tracker) =>
      (delete(trackerLinks)..where(
            (t) =>
                t.libraryId.equals(libraryId) & t.tracker.equalsValue(tracker),
          ))
          .go();

  // --- collections -----------------------------------------------------------

  Stream<List<CollectionWithCount>> watchCollections() {
    final itemCount = collectionEntries.libraryId.count();
    final query = select(collections).join([
      leftOuterJoin(
        collectionEntries,
        collectionEntries.collectionId.equalsExp(collections.id),
      ),
    ]);
    query.addColumns([itemCount]);
    query.groupBy([collections.id]);
    query.orderBy([
      OrderingTerm.asc(collections.createdAt),
      OrderingTerm.asc(collections.name),
    ]);

    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (
            collection: row.readTable(collections),
            itemCount: row.read(itemCount) ?? 0,
          ),
      ],
    );
  }

  Future<List<CollectionWithCount>> collectionsOnce() async {
    final rows = await watchCollections().first;
    return rows;
  }

  Future<int> insertCollection(CollectionsCompanion collection) =>
      into(collections).insert(collection);

  Future<void> deleteCollection(int id) {
    return (delete(collections)..where((t) => t.id.equals(id))).go();
  }

  Stream<List<CollectionMembershipRow>> watchCollectionMemberships() {
    return select(collectionEntries).watch();
  }

  Future<List<CollectionMembershipRow>> collectionMembershipsOnce() {
    return select(collectionEntries).get();
  }

  Future<void> addToCollection(int collectionId, int libraryId) async {
    await into(collectionEntries).insertOnConflictUpdate(
      CollectionEntriesCompanion.insert(
        collectionId: collectionId,
        libraryId: libraryId,
      ),
    );
    await touchCollection(collectionId);
  }

  Future<void> removeFromCollection(int collectionId, int libraryId) async {
    await (delete(collectionEntries)..where(
          (t) =>
              t.collectionId.equals(collectionId) &
              t.libraryId.equals(libraryId),
        ))
        .go();
    await touchCollection(collectionId);
  }

  Future<void> touchCollection(int collectionId) {
    return (update(collections)..where((t) => t.id.equals(collectionId))).write(
      CollectionsCompanion(updatedAt: Value(DateTime.now())),
    );
  }

  // --- bookmarks -------------------------------------------------------------

  Stream<List<BookmarkRow>> watchBookmarks(int libraryId) {
    return (select(bookmarks)
          ..where((t) => t.libraryId.equals(libraryId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<List<BookmarkRow>> bookmarksFor(int libraryId) {
    return (select(bookmarks)
          ..where((t) => t.libraryId.equals(libraryId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  /// Saves a bookmark, replacing any existing one at the same spot.
  Future<void> addBookmark({
    required int libraryId,
    required int chapterId,
    required double progress,
    required String preview,
  }) async {
    final clamped = progress.clamp(0.0, 1.0);
    await transaction(() async {
      await (delete(bookmarks)..where(
            (t) =>
                t.chapterId.equals(chapterId) &
                t.progress.isBetweenValues(clamped - 0.015, clamped + 0.015),
          ))
          .go();

      await into(bookmarks).insert(
        BookmarksCompanion.insert(
          libraryId: libraryId,
          chapterId: chapterId,
          progress: Value(clamped),
          preview: Value(preview),
        ),
      );
    });
  }

  Future<void> deleteBookmark(int id) {
    return (delete(bookmarks)..where((t) => t.id.equals(id))).go();
  }

  // --- downloads -------------------------------------------------------------

  Stream<List<DownloadRow>> watchDownloads() {
    return (select(downloads)..orderBy([
          (t) => OrderingTerm.asc(t.createdAt),
          (t) => OrderingTerm.asc(t.id),
        ]))
        .watch();
  }

  Future<List<DownloadRow>> downloadsOnce() => (select(
    downloads,
  )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();

  Future<DownloadRow?> downloadById(int id) {
    return (select(downloads)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<DownloadRow?> downloadForChapter(int chapterId) {
    return (select(
      downloads,
    )..where((t) => t.chapterId.equals(chapterId))).getSingleOrNull();
  }

  Future<int> insertDownload(DownloadsCompanion download) =>
      into(downloads).insert(download);

  Future<void> updateDownload(int id, DownloadsCompanion changes) {
    return (update(downloads)..where((t) => t.id.equals(id))).write(changes);
  }

  Future<void> deleteDownload(int id) {
    return (delete(downloads)..where((t) => t.id.equals(id))).go();
  }

  /// The oldest queued download, if any.
  Future<DownloadRow?> nextQueuedDownload() {
    return (select(downloads)
          ..where((t) => t.status.equalsValue(DownloadStatus.queued))
          ..orderBy([
            (t) => OrderingTerm.asc(t.createdAt),
            (t) => OrderingTerm.asc(t.id),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Atomically claims a queued download so only one worker runs it.
  Future<bool> claimDownload(int id) async {
    final changed =
        await (update(downloads)..where(
              (t) =>
                  t.id.equals(id) & t.status.equalsValue(DownloadStatus.queued),
            ))
            .write(
              DownloadsCompanion(
                status: const Value(DownloadStatus.downloading),
                progress: const Value(0),
                bytesDownloaded: const Value(0),
                bytesTotal: const Value(null),
                error: const Value(null),
                updatedAt: Value(DateTime.now()),
              ),
            );
    return changed > 0;
  }

  /// A process can die mid-download; queued means "try again on next start".
  Future<void> resetInterruptedDownloads() {
    return (update(
      downloads,
    )..where((t) => t.status.equalsValue(DownloadStatus.downloading))).write(
      DownloadsCompanion(
        status: const Value(DownloadStatus.queued),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }
}
