import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/services/content_type_detector.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

ExtractedPage _page({
  List<String> images = const [],
  String? text,
  ExtractedVideo? video,
  List<ExtractedChapter> chapters = const [],
  List<String> schemaTypes = const [],
  ExtractedKind? kindHint,
}) {
  return ExtractedPage(
    url: Uri.parse('https://example.com/story'),
    title: 'Test story',
    extractorId: 'test',
    imageUrls: images,
    textContent: text,
    video: video,
    chapters: chapters,
    schemaTypes: schemaTypes,
    kindHint: kindHint,
  );
}

List<String> _images(int count) => [
  for (var index = 0; index < count; index++)
    'https://example.com/pages/$index.jpg',
];

ExtractedChapter _chapter(String title, int index) => ExtractedChapter(
  title: title,
  url: Uri.parse('https://example.com/story/$index'),
);

void main() {
  const detector = ContentTypeDetector();

  test('a video wins as anime', () {
    final result = detector.detect(
      _page(
        video: ExtractedVideo(
          url: Uri.parse('https://cdn.example.com/master.m3u8'),
          mimeType: 'application/x-mpegURL',
        ),
        text: 'Comments ' * 300,
      ),
    );

    expect(result.type, ContentType.anime);
    expect(result.isConfident, isTrue);
    expect(result.signals, contains('The stream is HLS.'));
  });

  test('an image-heavy page is manga', () {
    final result = detector.detect(
      _page(images: _images(6), text: 'Short intro ' * 5),
    );

    expect(result.type, ContentType.manga);
    expect(result.confidence, greaterThan(0.5));
    expect(result.signals, contains('6 page images.'));
  });

  test('a long text page is a novel', () {
    final result = detector.detect(_page(text: 'A quiet sentence. ' * 160));

    expect(result.type, ContentType.novel);
    expect(result.isConfident, isTrue);
  });

  test('episode labels point at anime even without a video', () {
    final result = detector.detect(
      _page(
        chapters: [
          _chapter('Episode 1', 0),
          _chapter('Episode 2', 1),
          _chapter('Episode 3', 2),
        ],
      ),
    );

    expect(result.type, ContentType.anime);
    expect(result.confidence, greaterThan(0.5));
  });

  test('site hints always win', () {
    final result = detector.detect(
      _page(kindHint: ExtractedKind.manga, text: 'A long novel text ' * 100),
    );

    expect(result.type, ContentType.manga);
    expect(result.confidence, greaterThan(0.9));
  });

  test('structured comic data plus chapter links is manga', () {
    final result = detector.detect(
      _page(
        images: _images(3),
        chapters: [_chapter('Chapter 1', 0), _chapter('Chapter 2', 1)],
        schemaTypes: const ['ComicStory'],
      ),
    );

    expect(result.type, ContentType.manga);
  });

  test('structured video data is anime even without a direct source', () {
    final result = detector.detect(_page(schemaTypes: const ['VideoObject']));

    expect(result.type, ContentType.anime);
  });

  test('an empty page falls back to a low-confidence novel', () {
    final result = detector.detect(_page());

    expect(result.type, ContentType.novel);
    expect(result.confidence, lessThan(0.5));
    expect(result.isConfident, isFalse);
  });
}
