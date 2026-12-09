import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/content_type_detector.dart';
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
