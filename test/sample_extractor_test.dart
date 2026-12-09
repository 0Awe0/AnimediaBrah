import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FakeClient implements ExtractorHttpClient {
  _FakeClient(this.response);

  final ExtractorResponse response;
  int calls = 0;

  @override
  Future<ExtractorResponse> get(Uri uri) async {
    calls += 1;
    return response;
  }
}

const _storyHtml = '''
<!doctype html>
<html>
<head>
  <title>Paper Moon Club</title>
  <meta name="description" content="A demo story for parser authors.">
</head>
<body>
  <h1 class="story-title">Paper Moon Club</h1>
  <img class="story-cover" src="../covers/paper-moon.jpg">
  <p class="story-description">
    Three friends open a library that only appears after midnight.
  </p>
  <span class="story-author">Studio Hoshizora</span>
  <ol class="chapter-list">
    <li><a href="/read/paper-moon/1" data-number="1">Chapter 1</a></li>
    <li><a href="/read/paper-moon/2" data-number="2">Chapter 2</a></li>
  </ol>
  <div class="reader">
    <img src="/pages/1.jpg">
  </div>
</body>
</html>
''';

void main() {
  test('the sample plugin parses its documented markup', () async {
    final client = _FakeClient(
      ExtractorResponse(
        uri: Uri.parse('https://demo.animediabrah.example/story/paper-moon'),
        body: _storyHtml,
        contentType: 'text/html',
      ),
    );
    final extractor = SampleSiteExtractor(client: client);
    final uri = Uri.parse('https://demo.animediabrah.example/story/paper-moon');

    expect(extractor.canHandle(uri), isTrue);
    expect(
      extractor.canHandle(Uri.parse('https://example.com/story')),
      isFalse,
    );

    final page = await extractor.extract(uri);

    expect(page.extractorId, 'sample-site');
    expect(page.title, 'Paper Moon Club');
    expect(
      page.coverUrl,
      Uri.parse('https://demo.animediabrah.example/covers/paper-moon.jpg'),
    );
    expect(
      page.description,
      'Three friends open a library that only appears after midnight.',
    );
    expect(page.author, 'Studio Hoshizora');
    expect(page.siteName, 'Sample Studio');
    expect(page.kindHint, ExtractedKind.manga);
    expect(page.imageUrls, ['https://demo.animediabrah.example/pages/1.jpg']);
    expect(page.chapters.map((chapter) => chapter.title), [
      'Chapter 1',
      'Chapter 2',
    ]);
    expect(page.chapters.first.number, '1');
    expect(
      page.chapters.first.url,
      Uri.parse('https://demo.animediabrah.example/read/paper-moon/1'),
    );
  });

  test(
    'the generic parser handles the same page when the plugin is absent',
    () async {
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://demo.animediabrah.example/story/paper-moon'),
          body: _storyHtml,
        ),
      );
      final registry = ExtractorRegistry(
        fallback: GenericHtmlExtractor(client: client),
      );

      final page = await registry.extract(
        Uri.parse('https://demo.animediabrah.example/story/paper-moon'),
      );

      expect(page.extractorId, 'generic-html');
      expect(page.title, 'Paper Moon Club');
      expect(page.chapters, hasLength(2));
    },
  );

  test('registering the sample plugin makes it win for its host', () async {
    final client = _FakeClient(
      ExtractorResponse(
        uri: Uri.parse('https://demo.animediabrah.example/story/paper-moon'),
        body: _storyHtml,
      ),
    );
    final registry = ExtractorRegistry(
      fallback: GenericHtmlExtractor(client: client),
    )..register(SampleSiteExtractor(client: client));

    final page = await registry.extract(
      Uri.parse('https://demo.animediabrah.example/story/paper-moon'),
    );

    expect(page.extractorId, 'sample-site');
    expect(page.siteName, 'Sample Studio');
  });
}
