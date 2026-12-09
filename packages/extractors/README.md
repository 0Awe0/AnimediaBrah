# AnimediaBrah extractors

Modular page extractors for the AnimediaBrah app. The package ships **no
sources and no content**: it only reads public pages the user provides.

## What it does

- `ContentExtractor` — the plugin contract.
- `GenericHtmlExtractor` — fallback parser for public HTML.
- `ExtractorRegistry` — picks the first plugin that claims a URL, else the
  generic parser.
- `SampleSiteExtractor` — a complete walkthrough parser for the reserved
  `demo.animediabrah.example` host.
- `DioExtractorHttpClient` — Dio-based fetcher with friendly timeouts.
- Typed models for pages, chapters, image lists, and video sources.

The generic parser reads:

- Open Graph / Twitter / JSON-LD metadata (title, cover, description, author)
- chapter and episode links, with natural numeric sorting
- main-content image lists, including lazy-loading attributes
- `<video>`, `<source>`, `og:video`, and JSON-LD video URLs (HLS, DASH, MP4)
- readable text from `article`, `main`, and other common content containers

## Adding a site parser

```dart
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

final class ExampleExtractor implements ContentExtractor {
  @override
  String get id => 'example';

  @override
  String get displayName => 'Example site';

  @override
  String get description => 'Parses example.com story pages.';

  @override
  bool canHandle(Uri uri) => uri.host == 'example.com';

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    // Fetch with your own client, or reuse DioExtractorHttpClient.
    return ExtractedPage(
      url: uri,
      title: 'A story',
      extractorId: id,
      kindHint: ExtractedKind.manga,
      chapters: [
        ExtractedChapter(title: 'Chapter 1', url: uri, number: '1'),
      ],
    );
  }
}

void register(ExtractorRegistry registry) {
  registry.register(ExampleExtractor());
}
```

Register plugins once during app startup. The registry falls back to
`GenericHtmlExtractor` for URLs no plugin claims.

`SampleSiteExtractor` in `lib/src/sample_extractor.dart` is a full example:
selectors, relative-link resolution, chapters, and page images. The repository
guide at [`docs/EXTRACTORS.md`](../../docs/EXTRACTORS.md) walks through it, the
`ExtractedPage` fields, and the offline `ExtractorHttpClient` test seam.

## Rules

- Only public pages. No logins, paywalls, DRM, or rate-limit evasion.
- Do not hardcode content URLs or bundle catalogs.
- Keep parsers tolerant: a changed site should degrade to the generic parser,
  not crash the app.

## Tests

The sample parser's tests live in the app suite, so they can use the same fake
HTTP client as the rest of the import pipeline:

```sh
flutter test test/sample_extractor_test.dart
```

The package still analyzes on its own:

```sh
dart analyze
```
