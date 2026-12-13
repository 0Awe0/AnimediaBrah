import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/browser_page_snapshot.dart';
import 'package:animediabrah/domain/services/content_type_detector.dart';
import 'package:animediabrah/domain/services/import_page_mode.dart';
import 'package:animediabrah/domain/services/link_import_service.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FixedExtractor implements ContentExtractor {
  _FixedExtractor(this.page);

  final ExtractedPage page;

  @override
  String get id => 'test-site';

  @override
  String get displayName => 'Test site';

  @override
  String get description => 'Returns one canned page.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async => page;
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
  });

  tearDown(() => db.close());

  LinkImportService serviceFor(ExtractedPage page) {
    return LinkImportService(
      registry: ExtractorRegistry(fallback: _FixedExtractor(page)),
      detector: const ContentTypeDetector(),
      repository: repository,
    );
  }

  ExtractedPage mangaPage() {
    return ExtractedPage(
      url: Uri.parse('https://example.com/manga/lantern'),
      title: 'The Lantern Library',
      extractorId: 'test-site',
      coverUrl: Uri.parse('https://example.com/lantern.jpg'),
      description: 'A cozy mystery under paper moons.',
      author: 'Studio Hoshizora',
      siteName: 'Example Stories',
      kindHint: ExtractedKind.manga,
      chapters: [
        ExtractedChapter(
          title: 'Chapter 1',
          number: '1',
          url: Uri.parse('https://example.com/manga/lantern/1'),
        ),
        ExtractedChapter(
          title: 'Chapter 2',
          number: '2',
          url: Uri.parse('https://example.com/manga/lantern/2'),
        ),
      ],
    );
  }

  test('prepare maps the page into a reviewable preview', () async {
    final preview = await serviceFor(mangaPage())
        .prepare(Uri.parse('https://example.com/manga/lantern'));

    expect(preview.title, 'The Lantern Library');
    expect(preview.type, ContentType.manga);
    expect(preview.siteName, 'Example Stories');
    expect(preview.description, 'A cozy mystery under paper moons.');
    expect(preview.author, 'Studio Hoshizora');
    expect(preview.coverUrl, Uri.parse('https://example.com/lantern.jpg'));
    expect(preview.chapterCount, 2);
    expect(preview.isUpdate, isFalse);
    expect(preview.detection.isConfident, isTrue);
  });

  test('prepare uses the final redirected web URL', () async {
    final page = ExtractedPage(
      url: Uri.parse('https://new.example.net/library/5'),
      title: 'Moved story',
      extractorId: 'test-site',
      kindHint: ExtractedKind.novel,
    );

    final preview = await serviceFor(page)
        .prepare(Uri.parse('https://old.example.net/5'));

    expect(preview.url, Uri.parse('https://new.example.net/library/5'));
  });

  test('commit saves the entry and its chapters', () async {
    final service = serviceFor(mangaPage());
    final preview = await service.prepare(
      Uri.parse('https://example.com/manga/lantern'),
    );

    final result = await service.commit(preview);

    expect(result.updated, isFalse);
    expect(result.chapterCount, 2);
    expect(result.entry.id, isNotNull);

    final saved = await repository.findEntry(result.entry.id!);
    expect(saved, isNotNull);
    expect(saved!.title, 'The Lantern Library');
    expect(saved.type, ContentType.manga);
    expect(saved.coverUrl, 'https://example.com/lantern.jpg');

    final chapters = await repository.chaptersFor(result.entry.id!);
    expect(chapters.map((chapter) => chapter.title), [
      'Chapter 1',
      'Chapter 2',
    ]);
    expect(chapters.first.url, 'https://example.com/manga/lantern/1');
    expect(chapters.first.number, '1');
  });

  test('re-importing the same page updates instead of duplicating', () async {
    final service = serviceFor(mangaPage());
    final first = await service.commit(
      await service.prepare(Uri.parse('https://example.com/manga/lantern')),
    );
    await repository.setFavorite(first.entry.id!, true);

    final secondPreview = await service.prepare(
      Uri.parse('https://example.com/manga/lantern'),
    );
    expect(secondPreview.isUpdate, isTrue);
    expect(secondPreview.existingEntryId, first.entry.id);

    final second = await service.commit(secondPreview);
    expect(second.updated, isTrue);
    expect(second.entry.id, first.entry.id);
    expect(second.entry.isFavorite, isTrue);

    final all = await repository.libraryOnce();
    expect(all, hasLength(1));

    final chapters = await repository.chaptersFor(second.entry.id!);
    expect(chapters, hasLength(2));
  });

  test('a single readable page becomes one synthetic chapter', () async {
    final page = ExtractedPage(
      url: Uri.parse('https://example.com/one-shot'),
      title: 'One shot',
      extractorId: 'test-site',
      kindHint: ExtractedKind.novel,
      textContent: 'A quiet page under the lanterns. ' * 8,
    );

    final preview = await serviceFor(page)
        .prepare(Uri.parse('https://example.com/one-shot'));

    expect(preview.type, ContentType.novel);
    expect(preview.chapterCount, 1);
    expect(preview.chapters.single.title, 'Chapter 1');
    expect(preview.chapters.single.number, '1');
    expect(preview.chapters.single.url, 'https://example.com/one-shot');
  });

  test('pages without readable content keep an empty chapter list', () async {
    final page = ExtractedPage(
      url: Uri.parse('https://example.com/empty'),
      title: 'Empty page',
      extractorId: 'test-site',
    );

    final preview = await serviceFor(page)
        .prepare(Uri.parse('https://example.com/empty'));

    expect(preview.chapterCount, 0);
  });

  test('a series page without links does not invent a chapter', () async {
    final page = ExtractedPage(
      url: Uri.parse('https://example.com/manga/lantern'),
      title: 'The Lantern Library',
      extractorId: 'test-site',
      kindHint: ExtractedKind.manga,
      imageUrls: const [
        'https://example.com/covers/lantern.jpg',
        'https://example.com/covers/other.jpg',
        'https://example.com/covers/third.jpg',
      ],
      description: 'A cozy mystery under paper moons.',
    );

    final preview = await serviceFor(page)
        .prepare(Uri.parse('https://example.com/manga/lantern'));

    expect(preview.chapterCount, 0);
    expect(preview.canCommit(ContentType.manga, ImportPageMode.auto), isFalse);
    expect(
      preview.warningsFor(ContentType.manga, ImportPageMode.auto),
      isNotEmpty,
    );
    await expectLater(
      serviceFor(page).commit(preview),
      throwsA(isA<LinkImportException>()),
    );
  });

  test('a chapter page stays one chapter even with next links', () async {
    final page = ExtractedPage(
      url: Uri.parse('https://example.com/manga/lantern/chapter-4'),
      title: 'Chapter 4',
      extractorId: 'test-site',
      kindHint: ExtractedKind.manga,
      imageUrls: const [
        'https://example.com/pages/1.jpg',
        'https://example.com/pages/2.jpg',
        'https://example.com/pages/3.jpg',
      ],
      chapters: [
        ExtractedChapter(
          title: 'Next Chapter',
          number: '5',
          url: Uri.parse('https://example.com/manga/lantern/chapter-5'),
        ),
      ],
    );

    final preview = await serviceFor(page)
        .prepare(Uri.parse('https://example.com/manga/lantern/chapter-4'));

    expect(preview.pageRole.role.name, 'chapter');
    expect(preview.chapterCount, 1);
    expect(preview.chapters.single.title, 'Chapter 4');
    expect(
      preview.chapters.single.url,
      'https://example.com/manga/lantern/chapter-4',
    );
  });

  test('prepare reads the page captured in the browser', () async {
    final snapshotUrl = Uri.parse('https://example.com/manga/lantern');
    final snapshot = BrowserPageSnapshot(
      url: snapshotUrl,
      html:
          '<html><head><title>Rendered Lantern</title>'
          '<meta property="og:site_name" content="Rendered Site"></head>'
          '<body><article>${'A rendered chapter under the lanterns. ' * 6}'
          '</article>'
          '<a href="/manga/lantern/1">Chapter 1</a>'
          '<a href="/manga/lantern/2">Chapter 2</a>'
          '</body></html>',
    );
    final httpPage = ExtractedPage(
      url: snapshotUrl,
      title: 'HTTP fallback title',
      extractorId: 'test-site',
    );

    final preview = await serviceFor(httpPage)
        .prepare(snapshotUrl, snapshot: snapshot);

    expect(preview.usedRenderedPage, isTrue);
    expect(preview.title, 'Rendered Lantern');
    expect(preview.siteName, 'Rendered Site');
    expect(preview.chapterCount, 2);
  });

  test('a snapshot from another site is ignored', () async {
    final snapshot = BrowserPageSnapshot(
      url: Uri.parse('https://other.example/manga/lantern'),
      html:
          '<html><head><title>Other site</title></head>'
          '<body><article>${'Some other page. ' * 20}</article></body></html>',
    );

    final preview = await serviceFor(mangaPage()).prepare(
      Uri.parse('https://example.com/manga/lantern'),
      snapshot: snapshot,
    );

    expect(preview.usedRenderedPage, isFalse);
    expect(preview.title, 'The Lantern Library');
  });

  test('an empty snapshot falls back to the HTTP fetch', () async {
    final snapshot = BrowserPageSnapshot(
      url: Uri.parse('https://example.com/manga/lantern'),
      html: '',
    );

    final preview = await serviceFor(mangaPage()).prepare(
      Uri.parse('https://example.com/manga/lantern'),
      snapshot: snapshot,
    );

    expect(preview.usedRenderedPage, isFalse);
    expect(preview.chapterCount, 2);
  });

  test(
    'a one-shot series page can be saved as one chapter on request',
    () async {
      final page = ExtractedPage(
        url: Uri.parse('https://example.com/manga/paper-moon'),
        title: 'Paper Moon Club',
        extractorId: 'test-site',
        kindHint: ExtractedKind.manga,
        imageUrls: const [
          'https://example.com/pages/1.jpg',
          'https://example.com/pages/2.jpg',
          'https://example.com/pages/3.jpg',
        ],
        textContent: 'A one-shot story under paper moons. ' * 10,
      );

      final service = serviceFor(page);
      final preview = await service.prepare(
        Uri.parse('https://example.com/manga/paper-moon'),
      );

      expect(preview.pageRole.role.name, 'series');
      expect(preview.hasModeChoice, isTrue);
      expect(
        preview.canCommit(ContentType.manga, ImportPageMode.singleChapter),
        isTrue,
      );

      final result = await service.commit(
        preview,
        mode: ImportPageMode.singleChapter,
      );
      expect(result.chapterCount, 1);
      final chapters = await repository.chaptersFor(result.entry.id!);
      expect(chapters.single.url, 'https://example.com/manga/paper-moon');
    },
  );

  test('an embedded player can be saved as one chapter', () async {
    final page = ExtractedPage(
      url: Uri.parse('https://example.com/watch/moon-1'),
      title: 'Episode 1',
      extractorId: 'test-site',
      kindHint: ExtractedKind.anime,
      embedUrls: [Uri.parse('https://player.example/embed/moon-1')],
      schemaTypes: const ['TVEpisode'],
    );

    final preview = await serviceFor(page)
        .prepare(Uri.parse('https://example.com/watch/moon-1'));

    expect(
      preview.canCommit(ContentType.anime, ImportPageMode.singleChapter),
      isTrue,
    );
  });

  test('commit honors an explicit type and single-chapter mode', () async {
    final page = ExtractedPage(
      url: Uri.parse('https://example.com/manga/lantern'),
      title: 'The Lantern Library',
      extractorId: 'test-site',
      kindHint: ExtractedKind.manga,
      imageUrls: const [
        'https://example.com/pages/1.jpg',
        'https://example.com/pages/2.jpg',
        'https://example.com/pages/3.jpg',
      ],
      textContent: 'A quiet chapter under the lanterns. ' * 20,
      chapters: [
        ExtractedChapter(
          title: 'Chapter 1',
          number: '1',
          url: Uri.parse('https://example.com/manga/lantern/1'),
        ),
        ExtractedChapter(
          title: 'Chapter 2',
          number: '2',
          url: Uri.parse('https://example.com/manga/lantern/2'),
        ),
      ],
    );

    final service = serviceFor(page);
    final preview = await service.prepare(
      Uri.parse('https://example.com/manga/lantern'),
    );
    expect(
      preview.canCommit(ContentType.novel, ImportPageMode.singleChapter),
      isTrue,
    );

    final result = await service.commit(
      preview,
      type: ContentType.novel,
      mode: ImportPageMode.singleChapter,
    );

    expect(result.chapterCount, 1);
    final saved = await repository.findEntry(result.entry.id!);
    expect(saved!.type, ContentType.novel);
    final chapters = await repository.chaptersFor(result.entry.id!);
    expect(chapters, hasLength(1));
    expect(chapters.single.url, 'https://example.com/manga/lantern');
  });

  test('non-web links are rejected', () async {
    final service = serviceFor(mangaPage());

    await expectLater(
      service.prepare(Uri.parse('file:///etc/passwd')),
      throwsA(isA<LinkImportException>()),
    );
  });

  test('an existing library entry is detected before saving', () async {
    final entry = const LibraryEntry(
      title: 'Saved earlier',
      type: ContentType.manga,
      sourceUrl: 'https://example.com/manga/lantern',
    );
    final id = await repository.saveEntry(entry);

    final preview = await serviceFor(mangaPage())
        .prepare(Uri.parse('https://example.com/manga/lantern'));

    expect(preview.isUpdate, isTrue);
    expect(preview.existingEntryId, id);
  });
}
