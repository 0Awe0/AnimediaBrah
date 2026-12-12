import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/library_archive.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'backup merges across different IDs and preserves existing progress',
    () async {
      final original = AppDatabase(NativeDatabase.memory());
      final target = AppDatabase(NativeDatabase.memory());
      addTearDown(original.close);
      addTearDown(target.close);

      Future<int> addTitle(AppDatabase db, String slug) => db.insertEntry(
        LibraryEntriesCompanion.insert(
          title: slug,
          type: ContentType.manga,
          sourceUrl: 'https://example.org/$slug',
        ),
      );

      final libraryId = await addTitle(original, 'moon');
      final chapterId = await original
          .into(original.chapters)
          .insert(
            ChaptersCompanion.insert(
              libraryId: libraryId,
              title: 'Chapter 1',
              position: 0,
            ),
          );
      await original.recordProgress(
        libraryId: libraryId,
        chapterId: chapterId,
        progress: 0.5,
      );
      final shelf = await original.insertCollection(
        CollectionsCompanion.insert(name: 'Reading list'),
      );
      await original.addToCollection(shelf, libraryId);

      await addTitle(target, 'sun');
      final backup = await LibraryArchive(original).export(backup: true);
      final archive = LibraryArchive(target);
      expect(await archive.import(backup, backup: true), 1);
      final restored = (await target.entryByUrl('https://example.org/moon'))!;
      expect(restored.id, isNot(libraryId));
      final progress = (await target.latestHistoryFor(restored.id))!;
      expect(progress.progress, 0.5);
      expect(
        (await target.collectionMembershipsOnce()).single.libraryId,
        restored.id,
      );

      await target.recordProgress(
        libraryId: restored.id,
        chapterId: progress.chapterId,
        progress: 0.75,
      );
      expect(await archive.import(backup, backup: true), 0);
      expect((await target.latestHistoryFor(restored.id))?.progress, 0.75);
      expect(await target.chaptersFor(restored.id), hasLength(1));
    },
  );
}
