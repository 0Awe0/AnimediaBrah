import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/update_check_service.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _PageExtractor implements ContentExtractor {
  _PageExtractor(this.page);

  final ExtractedPage page;

  @override
  String get id => 'update-test';

  @override
  String get displayName => 'Update test';

  @override
  String get description => 'Returns a canned page.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async => page;
}

class _CountingExtractor implements ContentExtractor {
  _CountingExtractor({this.failure});

  final ExtractorException Function(Uri uri)? failure;
  int calls = 0;

  @override
  String get id => 'counting-test';

  @override
  String get displayName => 'Counting test';

  @override
  String get description => 'Counts requests and optionally fails.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    calls++;
    final fail = failure;
    if (fail != null) {
      throw fail(uri);
    }
    return ExtractedPage(
      url: uri,
      title: 'Page',
      extractorId: id,
      kindHint: ExtractedKind.manga,
    );
  }
}

class _FailingExtractor implements ContentExtractor {
  const _FailingExtractor();

  @override
  String get id => 'failing-test';

  @override
  String get displayName => 'Failing test';

  @override
  String get description => 'Always fails.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    throw const ExtractorException('The page is having a nap.');
  }
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late DateTime now;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
    now = DateTime(2026, 4, 5, 12);
  });

  tearDown(() => db.close());

  Future<int> seedEntry({
    String sourceUrl = 'https://example.com/manga/lantern',
    String title = 'The Lantern Library',
  }) async {
    final id = await repository.saveEntry(
      LibraryEntry(title: title, type: ContentType.manga, sourceUrl: sourceUrl),
    );
    await repository.replaceChapters(id, const [
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        url: 'https://example.com/chapter/1',
      ),
      ChapterDraft(
        title: 'Chapter 2',
        number: '2',
        url: 'https://example.com/chapter/2',
      ),
    ]);
    return id;
  }

  ExtractedPage pageWithChapters(List<String> numbers) {
    return ExtractedPage(
      url: Uri.parse('https://example.com/manga/lantern'),
      title: 'The Lantern Library',
      extractorId: 'update-test',
      kindHint: ExtractedKind.manga,
      chapters: [
        for (final number in numbers)
          ExtractedChapter(
            title: 'Chapter $number',
            number: number,
            url: Uri.parse('https://example.com/chapter/$number'),
          ),
      ],
    );
  }

  UpdateCheckService serviceFor(ContentExtractor extractor) {
    return UpdateCheckService(
      registry: ExtractorRegistry(fallback: extractor),
      repository: repository,
      now: () => now,
    );
  }

  test('finds, stores, then clears newly discovered chapters', () async {
    final id = await seedEntry();
    final service = serviceFor(
      _PageExtractor(pageWithChapters(['1', '2', '3'])),
    );

    final first = await service.checkAll();

    expect(first.newChapterCount, 1);
    expect(first.updates, hasLength(1));
    expect(first.updates.single.entry.title, 'The Lantern Library');
    expect(first.updates.single.newChapterTitles, ['Chapter 3']);
    expect(first.failures, isEmpty);

    final updated = await repository.findEntry(id);
    expect(updated!.newChapterCount, 1);
    expect(updated.lastCheckedAt, now);
    expect((await repository.chaptersFor(id)), hasLength(3));

    now = now.add(const Duration(hours: 6));
    final second = await service.checkAll();

    expect(second.newChapterCount, 0);
    expect(second.updates, isEmpty);
    // Unopened chapters stay badged until the user opens the title.
    expect((await repository.findEntry(id))!.newChapterCount, 1);
    expect((await repository.findEntry(id))!.lastCheckedAt, now);

    await repository.markUpdatesSeen(id);
    now = now.add(const Duration(hours: 6));
    final third = await service.checkAll();

    expect(third.newChapterCount, 0);
    expect((await repository.findEntry(id))!.newChapterCount, 0);
  });

  test('unseen badges accumulate until the title is opened', () async {
    final id = await seedEntry();

    await serviceFor(_PageExtractor(pageWithChapters(['1', '2', '3'])))
        .checkAll();
    expect((await repository.findEntry(id))!.newChapterCount, 1);

    final next = await serviceFor(
      _PageExtractor(pageWithChapters(['1', '2', '3', '4'])),
    ).checkAll();

    expect(next.newChapterCount, 1);
    expect((await repository.findEntry(id))!.newChapterCount, 2);

    await repository.markUpdatesSeen(id);
    expect((await repository.findEntry(id))!.newChapterCount, 0);
  });

  test('matches chapters by number when a source changes its URLs', () async {
    final id = await seedEntry();
    final page = ExtractedPage(
      url: Uri.parse('https://example.com/manga/lantern'),
      title: 'The Lantern Library',
      extractorId: 'update-test',
      chapters: [
        ExtractedChapter(
          title: 'Chapter 1',
          number: '1',
          url: Uri.parse('https://new.example/chapter/one'),
        ),
        ExtractedChapter(
          title: 'Chapter 2',
          number: '2',
          url: Uri.parse('https://new.example/chapter/two'),
        ),
      ],
    );

    final result = await serviceFor(_PageExtractor(page)).checkAll();

    expect(result.newChapterCount, 0);
    expect((await repository.findEntry(id))!.newChapterCount, 0);
  });

  test('a shorter source page never erases saved chapters', () async {
    final id = await seedEntry();
    final result = await serviceFor(_PageExtractor(pageWithChapters(['1'])))
        .checkAll();

    expect(result.updates, isEmpty);
    final chapters = await repository.chaptersFor(id);
    expect(chapters, hasLength(2));
    expect(chapters.map((chapter) => chapter.number), ['1', '2']);
  });

  test('a partial source page still adds the chapters it finds', () async {
    final id = await seedEntry();
    final result = await serviceFor(
      _PageExtractor(pageWithChapters(['1', '3'])),
    ).checkAll();

    expect(result.newChapterCount, 1);
    final chapters = await repository.chaptersFor(id);
    expect(chapters.map((chapter) => chapter.number), ['1', '2', '3']);
  });

  test('backfilling a missing chapter preserves saved chapter IDs', () async {
    final id = await seedEntry();
    final before = await repository.chaptersFor(id);

    await serviceFor(_PageExtractor(pageWithChapters(['0', '2']))).checkAll();

    final after = await repository.chaptersFor(id);
    expect(
      after.map((chapter) => chapter.number),
      containsAll(['0', '1', '2']),
    );
    for (final saved in before) {
      expect(
        after.singleWhere((chapter) => chapter.url == saved.url).id,
        saved.id,
      );
    }
  });

  test(
    'a broken source fails alone and keeps the saved chapter list',
    () async {
      final id = await seedEntry();
      final result = await serviceFor(const _FailingExtractor()).checkAll();

      expect(result.newChapterCount, 0);
      expect(result.failures, hasLength(1));
      expect(result.failures.single.entry.title, 'The Lantern Library');
      expect(result.failures.single.message, contains('nap'));

      final chapters = await repository.chaptersFor(id);
      expect(chapters.map((chapter) => chapter.title), [
        'Chapter 1',
        'Chapter 2',
      ]);
    },
  );

  test(
    'a page without readable chapters does not erase the library list',
    () async {
      final id = await seedEntry();
      final emptyPage = ExtractedPage(
        url: Uri.parse('https://example.com/manga/lantern'),
        title: 'The Lantern Library',
        extractorId: 'update-test',
      );

      final result = await serviceFor(_PageExtractor(emptyPage)).checkAll();

      expect(result.failures, isEmpty);
      expect(await repository.chaptersFor(id), hasLength(2));
      expect((await repository.findEntry(id))!.lastCheckedAt, now);
    },
  );

  test('entries without a web page are reported without a request', () async {
    final id = await seedEntry(sourceUrl: 'not a web page');

    final result = await serviceFor(_PageExtractor(pageWithChapters(['1'])))
        .checkAll();

    expect(result.failures, hasLength(1));
    expect(result.failures.single.message, contains('no web page'));
    expect((await repository.findEntry(id))!.lastCheckedAt, isNull);
  });

  test('spaces requests to the same host with jitter', () async {
    await repository.saveEntry(
      const LibraryEntry(
        title: 'First',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/one',
      ),
    );
    await repository.saveEntry(
      const LibraryEntry(
        title: 'Second',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/two',
      ),
    );
    await repository.saveEntry(
      const LibraryEntry(
        title: 'Other host',
        type: ContentType.manga,
        sourceUrl: 'https://other.example/three',
      ),
    );
    final waits = <Duration>[];
    final extractor = _CountingExtractor();
    final service = UpdateCheckService(
      registry: ExtractorRegistry(fallback: extractor),
      repository: repository,
      now: () => now,
      random: Random(1),
      hostDelay: const Duration(seconds: 2),
      hostJitter: 0.5,
      wait: (duration) async {
        waits.add(duration);
        now = now.add(duration);
      },
    );

    final result = await service.checkAll();

    expect(result.failures, isEmpty);
    expect(extractor.calls, 3);
    expect(waits, hasLength(1));
    expect(waits.single.inMilliseconds, inInclusiveRange(2000, 3000));
  });

  test(
    'a rate limit without Retry-After pauses the host for a while',
    () async {
      await repository.saveEntry(
        const LibraryEntry(
          title: 'First',
          type: ContentType.manga,
          sourceUrl: 'https://example.com/one',
        ),
      );
      final extractor = _CountingExtractor(
        failure: (_) => const ExtractorException(
          'The site asked us to slow down.',
          statusCode: 429,
        ),
      );
      final service = UpdateCheckService(
        registry: ExtractorRegistry(fallback: extractor),
        repository: repository,
        now: () => now,
      );

      await service.checkAll();
      expect(extractor.calls, 1);

      now = now.add(const Duration(minutes: 2));
      await service.checkAll();
      expect(extractor.calls, 1);

      now = now.add(const Duration(minutes: 4));
      await service.checkAll();
      expect(extractor.calls, 2);
    },
  );

  test('a rate-limited host is paused and skipped until later', () async {
    await repository.saveEntry(
      const LibraryEntry(
        title: 'First',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/one',
      ),
    );
    await repository.saveEntry(
      const LibraryEntry(
        title: 'Second',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/two',
      ),
    );
    final waits = <Duration>[];
    final extractor = _CountingExtractor(
      failure: (_) => const ExtractorException(
        'The site asked us to slow down.',
        statusCode: 429,
        retryAfter: Duration(minutes: 5),
      ),
    );
    final service = UpdateCheckService(
      registry: ExtractorRegistry(fallback: extractor),
      repository: repository,
      now: () => now,
      wait: (duration) async {
        waits.add(duration);
        now = now.add(duration);
      },
    );

    final first = await service.checkAll();
    expect(extractor.calls, 1);
    expect(first.failures, hasLength(2));
    expect(first.failures.last.message, contains('Skipped example.com'));
    expect(waits, isEmpty);

    final second = await service.checkAll();
    expect(extractor.calls, 1);
    expect(second.failures, hasLength(2));

    now = now.add(const Duration(minutes: 6));
    await service.checkAll();
    expect(extractor.calls, 2);
  });
}
