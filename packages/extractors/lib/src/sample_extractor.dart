import 'package:html/parser.dart' as html_parser;

import 'dio_extractor_client.dart';
import 'exception.dart';
import 'extractor.dart';
import 'models.dart';

/// A complete, deliberately tiny site parser.
///
/// It targets the reserved demo host `demo.animediabrah.example` and the
/// markup in `docs/EXTRACTORS.md`. Copy this file as a starting point for a
/// real parser, then swap the selectors and the [canHandle] host. The class
/// ships no content and is never pointed at a real site.
final class SampleSiteExtractor implements ContentExtractor {
  SampleSiteExtractor({ExtractorHttpClient? client})
    : _client = client ?? DioExtractorHttpClient();

  final ExtractorHttpClient _client;

  static const String demoHost = 'demo.animediabrah.example';
  static const String _siteName = 'Sample Studio';

  @override
  String get id => 'sample-site';

  @override
  String get displayName => 'Sample site';

  @override
  String get description =>
      'Demo parser for the fictional demo.animediabrah.example domain.';

  @override
  bool canHandle(Uri uri) => uri.host == demoHost;

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const ExtractorException('The sample parser only reads web pages.');
    }

    final response = await _client.get(uri);
    final document = html_parser.parse(response.body);
    final pageUrl = response.uri;

    final title =
        _clean(document.querySelector('.story-title')?.text) ??
        _clean(document.querySelector('title')?.text) ??
        pageUrl.host;

    final cover = _resolve(
      document.querySelector('.story-cover')?.attributes['src'],
      pageUrl,
    );

    final description =
        _clean(document.querySelector('.story-description')?.text) ??
        _clean(
          document
              .querySelector('meta[name="description"]')
              ?.attributes['content'],
        );

    final author = _clean(document.querySelector('.story-author')?.text);

    final chapters = <ExtractedChapter>[];
    for (final anchor in document.querySelectorAll('.chapter-list a[href]')) {
      final link = _resolve(anchor.attributes['href'], pageUrl);
      if (link == null) {
        continue;
      }
      chapters.add(
        ExtractedChapter(
          title: _clean(anchor.text) ?? 'Chapter ${chapters.length + 1}',
          url: link,
          number: _clean(anchor.attributes['data-number']),
        ),
      );
    }

    final imageUrls = [
      for (final image in document.querySelectorAll('.reader img[src]'))
        if (_resolve(image.attributes['src'], pageUrl) case final url?)
          url.toString(),
    ];

    return ExtractedPage(
      url: pageUrl,
      title: title,
      extractorId: id,
      coverUrl: cover,
      description: description,
      author: author,
      siteName: _siteName,
      chapters: chapters,
      imageUrls: imageUrls,
      kindHint: ExtractedKind.manga,
    );
  }

  Uri? _resolve(String? value, Uri base) {
    final raw = value?.trim();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(raw);
    return uri == null ? null : base.resolveUri(uri);
  }

  String? _clean(String? value) {
    final text = value?.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text == null || text.isEmpty ? null : text;
  }
}
