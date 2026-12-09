# Extractors

Extractors turn a public page into the small, typed shape the app understands:
a title, optional cover and description, a chapter or episode list, page images,
a video source, and readable text.

Everything lives in the local package
[`packages/extractors`](../packages/extractors):

```text
packages/extractors/
  lib/src/extractor.dart          # ContentExtractor contract
  lib/src/models.dart             # ExtractedPage, chapters, video
  lib/src/generic_extractor.dart  # HTML fallback
  lib/src/registry.dart           # plugin selection
  lib/src/sample_extractor.dart   # the walkthrough below
```

The package ships **no sites and no content**. It only reads pages the user
provides, and it never bypasses logins, paywalls, DRM, or rate limits.

## How selection works

`ExtractorRegistry` asks each registered plugin `canHandle(uri)` in order. The
first match wins. If none match, the `GenericHtmlExtractor` fallback runs.

The generic parser covers most public pages already:

- Open Graph, Twitter card, and JSON-LD metadata
- chapter/episode links with numeric sorting
- main-content image lists, including lazy-loading attributes
- `<video>`, `<source>`, `og:video`, and JSON-LD video URLs (HLS, DASH, MP4)
- readable text from article/main containers

Write a site parser when the general heuristics pick the wrong title, miss a
chapter list, or need a site-specific content type.

## The contract

```dart
abstract interface class ContentExtractor {
  String get id;          // stable, e.g. "sample-site"
  String get displayName; // shown in settings later
  String get description;
  bool canHandle(Uri uri);
  Future<ExtractedPage> extract(Uri uri);
}
```

Return only what you find. Leave optional fields null and the app's
`ContentTypeDetector` will guess manga, novel, or anime from the signals. Set
`kindHint` only when the parser truly knows better.

`ExtractedPage` fields:

| Field | Purpose |
| --- | --- |
| `url` | final URL after redirects; relative links resolve against it |
| `title` | required; fall back to the page host |
| `extractorId` | the plugin `id` |
| `coverUrl`, `description`, `author` | display metadata |
| `siteName` | where the page came from |
| `chapters` | chapter or episode links |
| `imageUrls` | page images for a single chapter |
| `video` | a direct HLS/DASH/MP4 source |
| `textContent` | readable text for a single text chapter |
| `kindHint` | `manga`, `novel`, or `anime` when known |

## Walkthrough: a complete sample plugin

`SampleSiteExtractor` parses this fictional page on the reserved
`demo.animediabrah.example` host:

```html
<h1 class="story-title">Paper Moon Club</h1>
<img class="story-cover" src="../covers/paper-moon.jpg">
<p class="story-description">Three friends open a library…</p>
<span class="story-author">Studio Hoshizora</span>

<ol class="chapter-list">
  <li><a href="/read/paper-moon/1" data-number="1">Chapter 1</a></li>
  <li><a href="/read/paper-moon/2" data-number="2">Chapter 2</a></li>
</ol>

<div class="reader">
  <img src="/pages/1.jpg">
</div>
```

The parser is about seventy lines:

1. `canHandle` claims exactly one host.
2. `extract` fetches the page with an injectable `ExtractorHttpClient`.
3. It reads selectors defensively, resolving every relative link against the
   final URL.
4. It returns `ExtractedPage` with `kindHint: ExtractedKind.manga`.

The source is [`sample_extractor.dart`](../packages/extractors/lib/src/sample_extractor.dart);
the matching test is [`test/sample_extractor_test.dart`](../test/sample_extractor_test.dart).

### Registering a plugin

Plugins are registered once at startup. The app does it in
`lib/app/providers.dart`:

```dart
final extractorRegistryProvider = Provider<ExtractorRegistry>((ref) {
  return ExtractorRegistry()..register(SampleSiteExtractor());
});
```

To add your parser, put the file in `packages/extractors/lib/src/`, export it
from `animediabrah_extractors.dart`, register it there, and add a test.

### Testing without the network

`ExtractorHttpClient` is the seam:

```dart
class FakeClient implements ExtractorHttpClient {
  @override
  Future<ExtractorResponse> get(Uri uri) async {
    return ExtractorResponse(
      uri: uri,
      body: '<h1 class="story-title">Paper Moon Club</h1>',
    );
  }
}

final extractor = SampleSiteExtractor(client: FakeClient());
final page = await extractor.extract(
  Uri.parse('https://demo.animediabrah.example/story/paper-moon'),
);
```

Run the app tests from the repository root:

```sh
flutter test
```

The package also has its own analyzer:

```sh
cd packages/extractors
dart analyze
```

## Failure behavior

Throw `ExtractorException` with a short, user-safe message when a page cannot
be read. The import sheet catches it and offers a retry. Never let a site
redesign crash the app: if a selector misses, return the fields you do have,
and let the registry's generic fallback handle unsupported pages.

## Rules

- Public pages only. No logins, paywalls, DRM, or rate-limit evasion.
- Do not bundle catalogs, content URLs, or credentials.
- Prefer metadata and semantic HTML over brittle layout selectors.
- Keep `id` stable; it is stored in logs and diagnostics.
- Respect the site's terms and robots guidance.
