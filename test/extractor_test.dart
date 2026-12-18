import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FakeClient implements ExtractorHttpClient {
  _FakeClient(this.response, {this.followUps = const {}});

  final ExtractorResponse response;
  final Map<Uri, ExtractorResponse> followUps;
  final requests = <Uri>[];
  int get calls => requests.length;

  @override
  Future<ExtractorResponse> get(Uri uri) async {
    requests.add(uri);
    if (requests.length == 1) return response;
    return followUps[uri] ??
        (throw const ExtractorException('Page unavailable'));
  }
}

class _SiteExtractor implements ContentExtractor {
  @override
  String get id => 'example-site';

  @override
  String get displayName => 'Example site';

  @override
  String get description => 'Test parser';

  @override
  bool canHandle(Uri uri) => uri.host == 'site.example';

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    return ExtractedPage(
      url: uri,
      title: 'Site page',
      extractorId: id,
      kindHint: ExtractedKind.manga,
    );
  }
}

final _html =
    '''
<!doctype html>
<html>
<head>
  <title>Ignored browser title</title>
  <meta property="og:title" content="The Lantern Library">
  <meta property="og:image" content="/images/lantern.jpg">
  <meta property="og:description" content="A cozy mystery under paper moons.">
  <meta property="og:site_name" content="Example Stories">
  <meta name="author" content="Studio Hoshizora">
  <meta property="og:video:url" content="https://cdn.example.com/episodes/12/master.m3u8">
  <script type="application/ld+json">
    {
      "@type": "TVSeries",
      "name": "The Lantern Library",
      "image": "/images/lantern.jpg"
    }
  </script>
</head>
<body>
  <nav>
    <a href="/story/chapter-2"><img data-src="/chapters/second.webp">Chapter 2</a>
    <a href="/story/chapter-1">Chapter 1</a>
    <a href="/about">About</a>
  </nav>
  <article>
    <img src="/pages/1.jpg">
    <img data-src="/pages/2.jpg">
    <img src="data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==">
    <img src="/brand/logo.png">
    <p>${'A quiet page under the lanterns. ' * 8}</p>
  </article>
</body>
</html>
''';

void main() {
  group('GenericHtmlExtractor', () {
    test(
      'follows a series full list and keeps the original series metadata',
      () async {
        final series = Uri.parse('https://example.com/manga/lantern/');
        final all = series.resolve('all-chapters/');
        final client = _FakeClient(
          ExtractorResponse(
            uri: series,
            body: '''
<title>The Lantern Library</title>
<a href="/reader/lantern-chapter-3/">Chapter 3</a>
<a href="https://elsewhere.example/manga/lantern/all-chapters/">All chapters</a>
<a href="/manga/other/all-chapters/">All chapters</a>
<a href="all-chapters/"><span>Click Here to Load All Chapters</span></a>
''',
          ),
          followUps: {
            all: ExtractorResponse(
              uri: all,
              body: '''
<title>All chapters</title>
<a href="/reader/lantern-chapter-3/">3-eng</a>
<a href="../../../../reader/lantern-chapter-2/">2-eng</a>
<a href="/reader/lantern-chapter-1/">1-eng</a>
<a href="all-chapters/">All chapters</a>
''',
            ),
          },
        );

        final page = await GenericHtmlExtractor(client: client).extract(series);

        expect(client.requests, [series, all]);
        expect(page.url, series);
        expect(page.title, 'The Lantern Library');
        expect(page.chapters.map((chapter) => chapter.number), ['1', '2', '3']);
        expect(
          page.chapters[1].url,
          series.resolve('/reader/lantern-chapter-2/'),
        );
      },
    );

    test(
      'keeps the partial list when the full list cannot be fetched',
      () async {
        final series = Uri.parse('https://example.com/anime/lantern/');
        final client = _FakeClient(
          ExtractorResponse(
            uri: series,
            body: '''
<a href="episode-1/">Episode 1</a>
<a href="all-episodes/">Show all episodes</a>
''',
          ),
        );

        final page = await GenericHtmlExtractor(client: client).extract(series);

        expect(client.requests, [series, series.resolve('all-episodes/')]);
        expect(page.chapters.single.number, '1');
      },
    );

    test(
      'follows a Watch now link to read a card-style episode list',
      () async {
        final series = Uri.parse('https://example.com/anime/lantern/');
        final watch = series.resolve('/watch/lantern');
        final longSynopsis = 'A long episode synopsis. ' * 12;
        final client = _FakeClient(
          ExtractorResponse(
            uri: series,
            body: '''
<title>Lantern - Watch Online</title>
<a href="/watch2gether">Watch2gether</a>
<a href="/watch/lantern">Watch Now</a>
''',
          ),
          followUps: {
            watch: ExtractorResponse(
              uri: watch,
              body:
                  '''
<title>Lantern</title>
<div data-episodes-container>
  <a class="ep-card" href="/watch/lantern?ep=1">
    <img src="/placeholder.svg" alt="The First Light">
    <h3>The First Light</h3>
    <p>$longSynopsis</p>
  </a>
  <a class="ep-card" href="/watch/lantern/2" data-episode="2">
    <img src="/placeholder.svg" alt="The Second Light">
    <h3>The Second Light</h3>
    <p>$longSynopsis</p>
  </a>
  <a class="ep-card" href="/watch/lantern?ep=3">
    <img src="/placeholder.svg" alt="The Third Light">
    <h3>03. The Third Light</h3>
    <p>$longSynopsis</p>
  </a>
</div>
''',
            ),
          },
        );

        final page = await GenericHtmlExtractor(client: client).extract(series);

        expect(client.requests, [series, watch]);
        expect(page.title, 'Lantern - Watch Online');
        expect(page.chapters.map((chapter) => chapter.number), ['1', '2', '3']);
        expect(page.chapters.map((chapter) => chapter.title), [
          'The First Light',
          'The Second Light',
          '03. The Third Light',
        ]);
        expect(page.chapters.map((chapter) => chapter.url.toString()), [
          'https://example.com/watch/lantern?ep=1',
          'https://example.com/watch/lantern/2',
          'https://example.com/watch/lantern?ep=3',
        ]);
        expect(
          page.chapters.every((chapter) => chapter.thumbnailUrl == null),
          isTrue,
        );
        expect(page.kindHint, ExtractedKind.anime);
      },
    );

    test(
      'uses data-episode markers to pick anime without episode URLs',
      () async {
        final page = Uri.parse('https://example.com/titles/lantern');
        final synopsis = 'A long episode synopsis. ' * 12;
        final client = _FakeClient(
          ExtractorResponse(
            uri: page,
            body:
                '''
<a href="/play/lantern/1" data-episode="1">
  <h3>Opening Light</h3>
  <p>$synopsis</p>
</a>
<a href="/play/lantern/2" data-episode="2">
  <h3>Second Light</h3>
  <p>$synopsis</p>
</a>
''',
          ),
        );

        final extracted = await GenericHtmlExtractor(client: client)
            .extract(page);

        expect(extracted.chapters.map((chapter) => chapter.number), ['1', '2']);
        expect(extracted.chapters.map((chapter) => chapter.title), [
          'Opening Light',
          'Second Light',
        ]);
        expect(extracted.kindHint, ExtractedKind.anime);
      },
    );

    test('ignores watch links on another host or unrelated path', () async {
      final series = Uri.parse('https://example.com/anime/lantern/');
      final client = _FakeClient(
        ExtractorResponse(
          uri: series,
          body: '''
<a href="https://other.example/watch/lantern">Watch Now</a>
<a href="/watch/other-show">Watch Now</a>
<a href="/watch2gether">Watch</a>
<a href="#episodes">Episodes</a>
''',
        ),
      );

      final page = await GenericHtmlExtractor(client: client).extract(series);

      expect(client.requests, [series]);
      expect(page.chapters, isEmpty);
    });

    test('reads metadata, images, video, and sorted chapters', () async {
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://example.com/story/12'),
          body: _html,
          contentType: 'text/html',
        ),
      );
      final extractor = GenericHtmlExtractor(client: client);

      final page = await extractor.extract(
        Uri.parse('https://example.com/story/12'),
      );

      expect(page.extractorId, 'generic-html');
      expect(page.title, 'The Lantern Library');
      expect(
        page.coverUrl,
        Uri.parse('https://example.com/images/lantern.jpg'),
      );
      expect(page.description, 'A cozy mystery under paper moons.');
      expect(page.author, 'Studio Hoshizora');
      expect(page.siteName, 'Example Stories');
      expect(page.textContent, contains('A quiet page under the lanterns.'));

      expect(page.imageUrls, [
        'https://example.com/pages/1.jpg',
        'https://example.com/pages/2.jpg',
      ]);

      expect(page.video, isNotNull);
      expect(
        page.video!.url.toString(),
        'https://cdn.example.com/episodes/12/master.m3u8',
      );
      expect(page.video!.isHls, isTrue);
      expect(page.video!.isProgressive, isFalse);

      expect(page.chapters.map((chapter) => chapter.title), [
        'Chapter 1',
        'Chapter 2',
      ]);
      expect(page.chapters.first.number, '1');
      expect(page.chapters.first.thumbnailUrl, isNull);
      expect(
        page.chapters.last.thumbnailUrl,
        page.url.resolve('/chapters/second.webp'),
      );
      expect(
        page.chapters.first.url,
        Uri.parse('https://example.com/story/chapter-1'),
      );
      expect(page.hasReadableContent, isTrue);
    });

    test('resolves links against the final redirect URL', () async {
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://new.example.net/library/5'),
          body: '<article><img src="../covers/cover.webp"></article>',
        ),
      );

      final page = await GenericHtmlExtractor(client: client)
          .extract(Uri.parse('https://old.example.net/5'));

      expect(
        page.imageUrls.single,
        'https://new.example.net/covers/cover.webp',
      );
    });

    test('treats direct HLS links as ready-to-play pages', () async {
      final client = _FakeClient(
        ExtractorResponse(uri: Uri.parse('https://unused.example/'), body: ''),
      );

      final page = await GenericHtmlExtractor(client: client)
          .extract(Uri.parse('https://cdn.example.com/show/episode-3.m3u8'));

      expect(client.calls, 0);
      expect(page.title, 'episode 3');
      expect(page.kindHint, ExtractedKind.anime);
      expect(page.video!.isHls, isTrue);
      expect(page.hasReadableContent, isTrue);
    });

    test('collects embedded players and skips ad frames', () async {
      final html = '''
<!doctype html>
<html>
<body>
  <article>Episode 1</article>
  <iframe src="https://player.example/embed/moon-1"></iframe>
  <iframe src="https://ads.doubleclick.net/frame/123"></iframe>
  <iframe src="/player/backup"></iframe>
</body>
</html>
''';
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://example.com/watch/moon-1'),
          body: html,
        ),
      );

      final page = await GenericHtmlExtractor(client: client)
          .extract(Uri.parse('https://example.com/watch/moon-1'));

      expect(page.embedUrls.map((uri) => uri.toString()), [
        'https://player.example/embed/moon-1',
        'https://example.com/player/backup',
      ]);
      expect(page.hasEmbeddedPlayer, isTrue);
    });

    test('reads chapter numbers from separated URLs and selects', () async {
      final html = '''
<!doctype html>
<html>
<body>
  <ul class="chapter-list">
    <li><a href="/manga/lantern/chapter-12">Read</a></li>
    <li><a href="/manga/lantern/episode_13">Read</a></li>
  </ul>
  <select class="chapter-list">
    <option value="/manga/lantern/14">Read</option>
    <option value="/manga/lantern/15">Read</option>
  </select>
</body>
</html>
''';
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://example.com/manga/lantern'),
          body: html,
        ),
      );

      final page = await GenericHtmlExtractor(client: client)
          .extract(Uri.parse('https://example.com/manga/lantern'));

      expect(page.chapters.map((chapter) => chapter.number), [
        '12',
        '13',
        '14',
        '15',
      ]);
    });

    test('keeps long chapter lists beyond the old limit', () async {
      final links = [
        for (var number = 1; number <= 600; number++)
          '<li><a href="/manga/lantern/chapter-$number">Chapter $number</a></li>',
      ].join();
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://example.com/manga/lantern'),
          body:
              '<html><body><ul class="chapter-list">$links</ul></body></html>',
        ),
      );

      final page = await GenericHtmlExtractor(client: client)
          .extract(Uri.parse('https://example.com/manga/lantern'));

      expect(page.chapters, hasLength(600));
      expect(page.chapters.last.number, '600');
    });
    test('parses a rendered capture without a network client', () {
      final page = GenericHtmlExtractor().parseHtml(
        '<html><head><title>Rendered page</title></head><body>'
        '<article>${'Rendered text under lanterns. ' * 5}</article>'
        '<img src="https://example.com/page-1.jpg">'
        '</body></html>',
        Uri.parse('https://example.com/read/1'),
      );

      expect(page.title, 'Rendered page');
      expect(page.url, Uri.parse('https://example.com/read/1'));
      expect(page.imageUrls, ['https://example.com/page-1.jpg']);
      expect(page.hasReadableContent, isTrue);
    });

    test('rejects non-http schemes', () async {
      await expectLater(
        GenericHtmlExtractor().extract(Uri.parse('file:///etc/passwd')),
        throwsA(isA<ExtractorException>()),
      );
    });

    test('reads multilingual and unlabelled chapter links', () async {
      final html = '''
<!doctype html>
<html>
<body>
  <article>
    <img src="/pages/1.jpg">
    <img src="/pages/2.jpg">
  </article>
  <ul class="chapter-list">
    <li><a href="/manga/lantern/1">1</a></li>
    <li><a href="/manga/lantern/2">2</a></li>
  </ul>
  <a href="/read/3">第3話</a>
  <a href="/read/4">Next Chapter 5</a>
</body>
</html>
''';
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://example.com/manga/lantern'),
          body: html,
        ),
      );

      final page = await GenericHtmlExtractor(client: client)
          .extract(Uri.parse('https://example.com/manga/lantern'));

      expect(page.chapters.map((chapter) => chapter.title), ['1', '2', '第3話']);
      expect(page.chapters.map((chapter) => chapter.number), ['1', '2', '3']);
    });
  });

  group('ExtractorRegistry', () {
    test('prefers a site parser and falls back to generic', () async {
      final client = _FakeClient(
        ExtractorResponse(
          uri: Uri.parse('https://other.example/story'),
          body: '<title>Other story</title>',
        ),
      );
      final registry = ExtractorRegistry(
        fallback: GenericHtmlExtractor(client: client),
      )..register(_SiteExtractor());

      final sitePage = await registry.extract(
        Uri.parse('https://site.example/story'),
      );
      expect(sitePage.extractorId, 'example-site');
      expect(sitePage.kindHint, ExtractedKind.manga);

      final genericPage = await registry.extract(
        Uri.parse('https://other.example/story'),
      );
      expect(genericPage.extractorId, 'generic-html');
      expect(genericPage.title, 'Other story');
      expect(client.calls, 1);
    });
  });
}
