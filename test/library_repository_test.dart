import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/bookmark.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;

  const entry = LibraryEntry(
    title: 'The Lantern Library',
    type: ContentType.anime,
    sourceUrl: 'https://example.com/anime/lantern-library',
    siteName: 'example.com',
    coverUrl: 'https://example.com/images/lantern.jpg',
    description: 'A cozy mystery under paper moons.',
    author: 'Studio Hoshizora',
    tags: ['cozy', 'mystery'],
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
  });

  tearDown(() => db.close());

  test('saves entries and decodes tag lists', () async {
    final id = await repository.saveEntry(entry);

    final saved = await repository.findEntry(id);
    expect(saved, isNotNull);
    expect(saved!.title, entry.title);
    expect(saved.type, ContentType.anime);
    expect(saved.tags, ['cozy', 'mystery']);
    expect(saved.author, 'Studio Hoshizora');

    final library = await repository.watchLibrary().first;
    expect(library, hasLength(1));
    expect(library.single.id, id);
  });

  test('re-importing a URL updates content and keeps user fields', () async {
    final id = await repository.saveEntry(entry);
    await repository.setFavorite(id, true);

    final secondId = await repository.saveEntry(
      const LibraryEntry(
        title: 'The Lantern Library: Season 2',
        type: ContentType.anime,
        sourceUrl: 'https://example.com/anime/lantern-library',
        description: 'The lanterns are back.',
        tags: [],
      ),
    );

    expect(secondId, id);
    final saved = await repository.findEntry(id);
    expect(saved!.title, 'The Lantern Library: Season 2');
    expect(saved.description, 'The lanterns are back.');
    expect(saved.isFavorite, isTrue);
    expect(saved.tags, ['cozy', 'mystery']);
    expect(await repository.libraryOnce(), hasLength(1));
  });

  test('changing a saved type keeps the entry and its chapters', () async {
    final id = await repository.saveEntry(entry);
    await repository.replaceChapters(id, const [
      ChapterDraft(title: 'Episode 1', number: '1'),
    ]);

    await repository.updateEntryType(id, ContentType.manga);

    final saved = await repository.findEntry(id);
    expect(saved!.type, ContentType.manga);
    expect(await repository.chaptersFor(id), hasLength(1));
  });

  test('chapters and progress feed the continue stream', () async {
    final id = await repository.saveEntry(entry);

    await repository.replaceChapters(id, const [
      ChapterDraft(
        title: 'Episode 1',
        number: '1',
        url: 'https://example.com/anime/lantern-library/1',
      ),
      ChapterDraft(
        title: 'Episode 2',
        number: '2',
        url: 'https://example.com/anime/lantern-library/2',
        durationSeconds: 1440,
      ),
    ]);

    final chapters = await repository.chaptersFor(id);
    expect(chapters, hasLength(2));
    expect(chapters.first.title, 'Episode 1');
    expect(chapters.last.durationSeconds, 1440);

    await repository.saveProgress(
      libraryId: id,
      chapterId: chapters.last.id!,
      progress: 0.66,
    );

    final continueItems = await repository.watchContinue().first;
    final item = continueItems.single;
    expect(item.entry.id, id);
    expect(item.chapter!.title, 'Episode 2');
    expect(item.progress, 0.66);

    final history = await repository.watchHistory().first;
    expect(history.single.completed, isFalse);

    await repository.clearHistoryFor(id);
    expect(await repository.watchHistory().first, isEmpty);
    expect(await repository.latestHistoryFor(id), isNull);
  });

  test('removing an entry removes its chapters', () async {
    final id = await repository.saveEntry(entry);
    await repository.replaceChapters(id, const [
      ChapterDraft(title: 'Episode 1', number: '1'),
    ]);

    await repository.deleteEntry(id);

    expect(await repository.findEntry(id), isNull);
    expect(await repository.chaptersFor(id), isEmpty);
  });

  test('streams chapters across every library entry', () async {
    final first = await repository.saveEntry(entry);
    final second = await repository.saveEntry(
      const LibraryEntry(
        title: 'Sakura Static',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/manga/sakura',
      ),
    );
    await repository.replaceChapters(first, const [
      ChapterDraft(title: 'Episode 1', number: '1'),
      ChapterDraft(title: 'Episode 2', number: '2'),
    ]);
    await repository.replaceChapters(second, const [
      ChapterDraft(title: 'Chapter 1', number: '1'),
    ]);

    final chapters = await repository.watchAllChapters().first;
    expect(chapters, hasLength(3));
    expect(chapters.map((chapter) => chapter.libraryId).toSet(), {
      first,
      second,
    });
  });

  test('bookmarks save, replace nearby spots, and delete', () async {
    final id = await repository.saveEntry(entry);
    await repository.replaceChapters(id, const [
      ChapterDraft(title: 'Episode 1', number: '1'),
    ]);
    final chapter = (await repository.chaptersFor(id)).single;

    await repository.addBookmark(
      BookmarkDraft(
        libraryId: id,
        chapterId: chapter.id!,
        progress: 0.25,
        preview: 'Page 4',
      ),
    );
    await repository.addBookmark(
      BookmarkDraft(
        libraryId: id,
        chapterId: chapter.id!,
        progress: 0.26,
        preview: 'Page 5',
      ),
    );

    final saved = await repository.bookmarksFor(id);
    expect(saved, hasLength(1));
    expect(saved.single.preview, 'Page 5');
    expect(saved.single.progress, closeTo(0.26, 0.0001));

    final streamed = await repository.watchBookmarks(id).first;
    expect(streamed, hasLength(1));

    await repository.deleteBookmark(saved.single.id!);
    expect(await repository.bookmarksFor(id), isEmpty);
  });

  test('removing an entry removes its bookmarks', () async {
    final id = await repository.saveEntry(entry);
    await repository.replaceChapters(id, const [
      ChapterDraft(title: 'Episode 1', number: '1'),
    ]);
    final chapter = (await repository.chaptersFor(id)).single;
    await repository.addBookmark(
      BookmarkDraft(libraryId: id, chapterId: chapter.id!, progress: 0.5),
    );

    await repository.deleteEntry(id);

    expect(await repository.bookmarksFor(id), isEmpty);
  });

  test(
    'merging chapters follows the source order and keeps existing ids',
    () async {
      final id = await repository.saveEntry(entry);
      await repository.replaceChapters(id, const [
        ChapterDraft(
          title: 'Chapter 1',
          number: '1',
          url: 'https://example.com/manga/lantern/1',
        ),
        ChapterDraft(
          title: 'Chapter 2',
          number: '2',
          url: 'https://example.com/manga/lantern/2',
        ),
        ChapterDraft(
          title: 'Chapter 3',
          number: '3',
          url: 'https://example.com/manga/lantern/3',
        ),
      ]);
      final before = await repository.chaptersFor(id);
      await repository.saveProgress(
        libraryId: id,
        chapterId: before[1].id!,
        progress: 0.5,
      );

      final added = await repository.mergeChapters(id, const [
        ChapterDraft(
          title: 'Chapter 4',
          number: '4',
          url: 'https://example.com/manga/lantern/4',
        ),
        ChapterDraft(
          title: 'Chapter 3',
          number: '3',
          url: 'https://example.com/manga/lantern/3',
        ),
        ChapterDraft(
          title: 'Chapter 2',
          number: '2',
          url: 'https://example.com/manga/lantern/2',
        ),
        ChapterDraft(
          title: 'Chapter 1',
          number: '1',
          url: 'https://example.com/manga/lantern/1',
        ),
      ]);

      expect(added.map((chapter) => chapter.number), ['4']);
      final after = await repository.chaptersFor(id);
      expect(after.map((chapter) => chapter.number), ['4', '3', '2', '1']);
      expect(after.map((chapter) => chapter.position), [0, 1, 2, 3]);
      for (final old in before) {
        expect(
          after.singleWhere((chapter) => chapter.url == old.url).id,
          old.id,
        );
      }
      final history = await repository.historyForChapter(id, before[1].id!);
      expect(history!.progress, 0.5);
    },
  );

  test('merging keeps chapters missing from the source after it', () async {
    final id = await repository.saveEntry(entry);
    await repository.replaceChapters(id, const [
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        url: 'https://example.com/manga/lantern/1',
      ),
      ChapterDraft(
        title: 'Chapter 2',
        number: '2',
        url: 'https://example.com/manga/lantern/2',
      ),
      ChapterDraft(
        title: 'Chapter 3',
        number: '3',
        url: 'https://example.com/manga/lantern/3',
      ),
    ]);

    await repository.mergeChapters(id, const [
      ChapterDraft(
        title: 'Chapter 3',
        number: '3',
        url: 'https://example.com/manga/lantern/3',
      ),
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        url: 'https://example.com/manga/lantern/1',
      ),
    ]);

    final chapters = await repository.chaptersFor(id);
    expect(chapters.map((chapter) => chapter.number), ['3', '1', '2']);
    expect(chapters.map((chapter) => chapter.position), [0, 1, 2]);
  });
}
