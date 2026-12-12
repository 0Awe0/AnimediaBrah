import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/calendar_day.dart';
import '../../core/utils/web_links.dart';

/// Portable library data. IDs in an archive are references within that file.
class LibraryArchive {
  const LibraryArchive(this._db);

  final AppDatabase _db;

  Future<String> export({required bool backup}) => _db.transaction(() async {
    final entries = await _db.select(_db.libraryEntries).get();
    final chapters = await _db.select(_db.chapters).get();
    final collections = await _db.select(_db.collections).get();
    final memberships = await _db.select(_db.collectionEntries).get();
    return const JsonEncoder.withIndent('  ').convert({
      'format': backup ? 'animediabrah-backup' : 'animediabrah-library',
      'version': 1,
      'titles': [for (final row in entries) row.toJson()],
      'chapters': [
        for (final row in chapters)
          row
              .copyWith(
                isDownloaded: false,
                readAt: backup ? Value(row.readAt) : const Value(null),
              )
              .toJson(),
      ],
      'collections': [for (final row in collections) row.toJson()],
      'memberships': [for (final row in memberships) row.toJson()],
      'trackers': [
        for (final row in await _db.select(_db.trackerLinks).get())
          row.toJson(),
      ],
      if (backup) ...{
        'history': [
          for (final row in await _db.select(_db.historyEntries).get())
            row.toJson(),
        ],
        'bookmarks': [
          for (final row in await _db.select(_db.bookmarks).get()) row.toJson(),
        ],
        'activity': [
          for (final row in await _db.select(_db.activityDays).get())
            row.toJson(),
        ],
      },
    });
  });

  /// Merges an archive without replacing titles or saved progress already on
  /// the device. An invalid row rolls back the entire import.
  Future<int> import(String text, {required bool backup}) {
    final json = jsonDecode(text);
    final format = backup ? 'animediabrah-backup' : 'animediabrah-library';
    if (json is! Map<String, dynamic> ||
        json['format'] != format ||
        json['version'] != 1) {
      throw const FormatException('Unsupported AnimediaBrah file.');
    }

    return _db.transaction(() async {
      final titles = <int, int>{};
      var added = 0;
      for (final row in _rows(json, 'titles', LibraryEntryRow.fromJson)) {
        if (normalizeWebUri(row.sourceUrl) == null ||
            titles.containsKey(row.id)) {
          throw const FormatException('Invalid title in archive.');
        }
        final existing = await _db.entryByUrl(row.sourceUrl);
        if (existing != null) {
          titles[row.id] = existing.id;
          continue;
        }
        titles[row.id] = await _db
            .into(_db.libraryEntries)
            .insert(row.toCompanion(false).copyWith(id: const Value.absent()));
        added++;
      }

      final chapters = <int, ({int id, int originalLibraryId})>{};
      final storedChapters = <int, List<ChapterRow>>{};
      for (final row in _rows(json, 'chapters', ChapterRow.fromJson)) {
        final libraryId = _reference(titles, row.libraryId);
        if (chapters.containsKey(row.id)) {
          throw const FormatException('Duplicate chapter in archive.');
        }
        final stored = storedChapters[libraryId] ??= await _db.chaptersFor(
          libraryId,
        );
        final existing = stored
            .where(
              (chapter) =>
                  chapter.url == row.url &&
                  (chapter.position == row.position ||
                      chapter.title == row.title),
            )
            .firstOrNull;
        final position =
            stored.any((chapter) => chapter.position == row.position)
            ? stored.fold(
                0,
                (next, chapter) =>
                    chapter.position >= next ? chapter.position + 1 : next,
              )
            : row.position;
        final id =
            existing?.id ??
            await _db
                .into(_db.chapters)
                .insert(
                  row
                      .toCompanion(false)
                      .copyWith(
                        id: const Value.absent(),
                        libraryId: Value(libraryId),
                        position: Value(position),
                        isDownloaded: const Value(false),
                        readAt: Value(backup ? row.readAt : null),
                      ),
                );
        if (existing == null) {
          stored.add(
            row.copyWith(id: id, libraryId: libraryId, position: position),
          );
        }
        chapters[row.id] = (id: id, originalLibraryId: row.libraryId);
      }

      final collections = <int, int>{};
      for (final row in _rows(json, 'collections', CollectionRow.fromJson)) {
        final existing = await (_db.select(
          _db.collections,
        )..where((table) => table.name.equals(row.name))).getSingleOrNull();
        collections[row.id] =
            existing?.id ??
            await _db
                .into(_db.collections)
                .insert(
                  row.toCompanion(false).copyWith(id: const Value.absent()),
                );
      }
      for (final row in _rows(
        json,
        'memberships',
        CollectionMembershipRow.fromJson,
      )) {
        await _db
            .into(_db.collectionEntries)
            .insert(
              row
                  .toCompanion(false)
                  .copyWith(
                    collectionId: Value(
                      _reference(collections, row.collectionId),
                    ),
                    libraryId: Value(_reference(titles, row.libraryId)),
                  ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      if (json.containsKey('trackers')) {
        for (final row in _rows(json, 'trackers', TrackerLink.fromJson)) {
          await _db
              .into(_db.trackerLinks)
              .insert(
                row
                    .toCompanion(false)
                    .copyWith(
                      libraryId: Value(_reference(titles, row.libraryId)),
                    ),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }

      if (backup) {
        int chapterFor(int chapterId, int libraryId) {
          final chapter = chapters[chapterId];
          if (chapter == null || chapter.originalLibraryId != libraryId) {
            throw const FormatException('Invalid chapter reference.');
          }
          return chapter.id;
        }

        for (final row in _rows(json, 'history', HistoryEntryRow.fromJson)) {
          final chapterId = chapterFor(row.chapterId, row.libraryId);
          await _db.noteActivity(
            chapterId,
            calendarDay(row.updatedAt.toLocal()),
          );
          final libraryId = _reference(titles, row.libraryId);
          final existing =
              await (_db.select(_db.historyEntries)..where(
                    (table) =>
                        table.libraryId.equals(libraryId) &
                        table.chapterId.equals(chapterId),
                  ))
                  .getSingleOrNull();
          if (existing != null) continue;
          await _db
              .into(_db.historyEntries)
              .insert(
                row
                    .toCompanion(false)
                    .copyWith(
                      id: const Value.absent(),
                      libraryId: Value(libraryId),
                      chapterId: Value(chapterId),
                    ),
              );
          if (row.completed) {
            await (_db.update(_db.chapters)..where(
                  (table) => table.id.equals(chapterId) & table.readAt.isNull(),
                ))
                .write(ChaptersCompanion(readAt: Value(row.updatedAt)));
          }
        }
        if (json.containsKey('activity')) {
          for (final row in _rows(json, 'activity', ActivityDay.fromJson)) {
            final chapter = chapters[row.chapterId];
            if (chapter == null) {
              throw const FormatException('Missing archive chapter.');
            }
            await _db.noteActivity(chapter.id, row.day);
          }
        }
        for (final row in _rows(json, 'bookmarks', BookmarkRow.fromJson)) {
          final chapterId = chapterFor(row.chapterId, row.libraryId);
          final existing =
              await (_db.select(_db.bookmarks)
                    ..where(
                      (table) =>
                          table.chapterId.equals(chapterId) &
                          table.progress.equals(row.progress),
                    )
                    ..limit(1))
                  .getSingleOrNull();
          if (existing == null) {
            await _db
                .into(_db.bookmarks)
                .insert(
                  row
                      .toCompanion(false)
                      .copyWith(
                        id: const Value.absent(),
                        libraryId: Value(_reference(titles, row.libraryId)),
                        chapterId: Value(chapterId),
                      ),
                );
          }
        }
      }
      return added;
    });
  }

  static Iterable<T> _rows<T>(
    Map<String, dynamic> json,
    String key,
    T Function(Map<String, dynamic>) parse,
  ) sync* {
    final rows = json[key];
    if (rows is! List) throw FormatException('Missing $key.');
    for (final row in rows) {
      if (row is! Map<String, dynamic>) throw FormatException('Invalid $key.');
      yield parse(row);
    }
  }

  static int _reference(Map<int, int> ids, int source) =>
      ids[source] ??
      (throw const FormatException('Missing archive reference.'));
}
