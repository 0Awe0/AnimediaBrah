import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/chapter_content.dart';
import 'package:animediabrah/domain/services/chapter_content_service.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FakeExtractor implements ContentExtractor {
  _FakeExtractor(this.page, {this.error});

  final ExtractedPage page;
  final ExtractorException? error;

  @override
  String get id => 'fake-site';

  @override
  String get displayName => 'Fake site';

  @override
  String get description => 'Returns one canned page.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    final failure = error;
    if (failure != null) {
      throw failure;
    }
    return page;
  }
}

ChapterContentService serviceFor(
  ExtractedPage page, {
  ExtractorException? error,
}) {
  return ChapterContentService(
    registry: ExtractorRegistry(fallback: _FakeExtractor(page, error: error)),
  );
}

Chapter chapterWith(String? url) {
  return Chapter(libraryId: 1, title: 'Chapter 1', position: 0, url: url);
}

void main() {
  final base = Uri.parse('https://example.com/manga/lantern/1');

  test('manga extraction keeps the page image list', () async {
    final service = serviceFor(
      ExtractedPage(
        url: base,
        title: 'Lantern 1',
        extractorId: 'fake-site',
        imageUrls: [
          'https://example.com/pages/1.jpg',
          'https://example.com/pages/2.webp',
          'not a url',
        ],
      ),
    );

    final content = await service.loadManga(chapterWith(base.toString()));

    expect(content.pageCount, 2);
    expect(content.title, 'Lantern 1');
    expect(content.pages.first, Uri.parse('https://example.com/pages/1.jpg'));
  });

  test('a chapter that is an image is a one-page chapter', () async {
    final service = serviceFor(
      ExtractedPage(url: base, title: 'unused', extractorId: 'fake-site'),
    );

    final content = await service.loadManga(
      chapterWith('https://example.com/pages/001.png'),
    );

    expect(content.pages, [Uri.parse('https://example.com/pages/001.png')]);
  });

  test('a page with no images explains the problem', () async {
    final service = serviceFor(
      ExtractedPage(url: base, title: 'Empty', extractorId: 'fake-site'),
    );

    expect(
      () => service.loadManga(chapterWith(base.toString())),
      throwsA(isA<ChapterContentException>()),
    );
  });

  test('novel extraction returns readable text', () async {
    final service = serviceFor(
      ExtractedPage(
        url: base,
        title: 'Lantern 1',
        extractorId: 'fake-site',
        textContent: 'The lanterns woke one by one. ' * 8,
      ),
    );

    final content = await service.loadNovel(chapterWith(base.toString()));

    expect(content.text, contains('The lanterns woke'));
    expect(content.title, 'Lantern 1');
  });

  test('novel extraction rejects pages without text', () async {
    final service = serviceFor(
      ExtractedPage(url: base, title: 'Silent', extractorId: 'fake-site'),
    );

    expect(
      () => service.loadNovel(chapterWith(base.toString())),
      throwsA(isA<ChapterContentException>()),
    );
  });

  test('a direct video link plays without a second fetch', () async {
    final service = serviceFor(
      ExtractedPage(url: base, title: 'unused', extractorId: 'fake-site'),
    );

    final content = await service.loadVideo(
      chapterWith('https://cdn.example.com/episode.m3u8'),
    );

    expect(content.url, Uri.parse('https://cdn.example.com/episode.m3u8'));
    expect(content.mimeType, 'application/x-mpegURL');
  });

  test('an episode without a stream explains why it cannot play', () async {
    final service = serviceFor(
      ExtractedPage(
        url: base,
        title: 'Episode 1',
        extractorId: 'fake-site',
        chapters: [ExtractedChapter(title: 'Episode 1', url: base)],
      ),
    );

    await expectLater(
      service.loadVideo(chapterWith(base.toString())),
      throwsA(
        isA<ChapterContentException>().having(
          (error) => error.message,
          'message',
          contains('No playable video was found'),
        ),
      ),
    );
  });

  test('extractor failures become friendly reader errors', () async {
    final service = serviceFor(
      ExtractedPage(url: base, title: 'unused', extractorId: 'fake-site'),
      error: const ExtractorException('The site is taking a nap.'),
    );

    expect(
      () => service.loadManga(chapterWith(base.toString())),
      throwsA(
        isA<ChapterContentException>().having(
          (error) => error.message,
          'message',
          contains('taking a nap'),
        ),
      ),
    );
  });

  test('chapters without a web URL are rejected', () async {
    final service = serviceFor(
      ExtractedPage(url: base, title: 'unused', extractorId: 'fake-site'),
    );

    expect(
      () => service.loadManga(chapterWith(null)),
      throwsA(isA<ChapterContentException>()),
    );
  });

  test('extracted video links must be web addresses', () async {
    final service = serviceFor(
      ExtractedPage(
        url: base,
        title: 'Episode 1',
        extractorId: 'fake-site',
        video: ExtractedVideo(url: Uri.parse('file:///C:/secret.mp4')),
      ),
    );

    expect(
      () => service.loadVideo(chapterWith(base.toString())),
      throwsA(
        isA<ChapterContentException>().having(
          (error) => error.message,
          'message',
          contains("isn't a web address"),
        ),
      ),
    );
  });

  test('image links without a host are dropped', () async {
    final service = serviceFor(
      ExtractedPage(
        url: base,
        title: 'Lantern 1',
        extractorId: 'fake-site',
        imageUrls: ['https:///no-host.jpg', 'https://example.com/pages/1.jpg'],
      ),
    );

    final content = await service.loadManga(chapterWith(base.toString()));
    expect(content.pages, [Uri.parse('https://example.com/pages/1.jpg')]);
  });
}
