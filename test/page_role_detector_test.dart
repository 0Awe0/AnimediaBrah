import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/services/page_role_detector.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

ExtractedPage _page({
  required String url,
  String title = 'A story',
  List<ExtractedChapter> chapters = const [],
  List<String> images = const [],
  String? text,
  List<String> schemaTypes = const [],
  ExtractedKind? kindHint,
}) {
  return ExtractedPage(
    url: Uri.parse(url),
    title: title,
    extractorId: 'test',
    chapters: chapters,
    imageUrls: images,
    textContent: text,
    schemaTypes: schemaTypes,
    kindHint: kindHint,
  );
}

List<String> _images(int count) => [
  for (var index = 0; index < count; index++)
    'https://example.com/pages/$index.jpg',
];

ExtractedChapter _chapter(String title, int number) => ExtractedChapter(
  title: title,
  number: '$number',
  url: Uri.parse('https://example.com/read/$number'),
);

void main() {
  const detector = PageRoleDetector();

  test('a page with several chapter links is a series', () {
    final result = detector.detect(
      _page(
        url: 'https://example.com/manga/lantern',
        chapters: [_chapter('Chapter 1', 1), _chapter('Chapter 2', 2)],
      ),
    );

    expect(result.role, PageRole.series);
    expect(result.isConfident, isTrue);
  });

  test('a readable chapter address is a chapter', () {
    final result = detector.detect(
      _page(
        url: 'https://example.com/manga/lantern/chapter-4',
        title: 'Chapter 4',
        images: _images(4),
      ),
    );

    expect(result.role, PageRole.chapter);
    expect(result.isConfident, isTrue);
  });

  test('a series address without links is not treated as a chapter', () {
    final result = detector.detect(
      _page(
        url: 'https://example.com/manga/paper-moon',
        title: 'Paper Moon Club',
        images: _images(4),
        text: 'A cozy story about three friends. ' * 4,
      ),
    );

    expect(result.role, PageRole.series);
    expect(result.isConfident, isTrue);
  });

  test('Japanese chapter titles are recognised', () {
    final result = detector.detect(
      _page(
        url: 'https://example.com/read/8821',
        title: '第4話 桜の下で',
        images: _images(6),
      ),
    );

    expect(result.role, PageRole.chapter);
    expect(result.isConfident, isTrue);
  });

  test('a numeric trailing address is treated as a chapter', () {
    final result = detector.detect(
      _page(url: 'https://example.com/manga/lantern/12', images: _images(8)),
    );

    expect(result.role, PageRole.chapter);
  });

  test('a structured series page is a series without links', () {
    final result = detector.detect(
      _page(
        url: 'https://example.com/library/paper-moon',
        schemaTypes: const ['ComicSeries'],
      ),
    );

    expect(result.role, PageRole.series);
    expect(result.isConfident, isTrue);
  });

  test('an empty page stays ambiguous', () {
    final result = detector.detect(_page(url: 'https://example.com/a/b'));

    expect(result.role, PageRole.unknown);
    expect(result.isConfident, isFalse);
  });
}
