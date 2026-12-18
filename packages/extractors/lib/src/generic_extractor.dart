import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'dio_extractor_client.dart';
import 'exception.dart';
import 'extractor.dart';
import 'models.dart';

class _ChapterExtraction {
  const _ChapterExtraction(this.chapters, {required this.hasEpisodeMarkers});

  final List<ExtractedChapter> chapters;
  final bool hasEpisodeMarkers;
}

/// Generic public-HTML fallback. It reads whatever metadata, chapter links,
/// images, text, and video sources it can find, without site-specific rules.
class GenericHtmlExtractor implements ContentExtractor {
  GenericHtmlExtractor({ExtractorHttpClient? client})
    : _client = client ?? DioExtractorHttpClient();

  static final RegExp _chapterNumber = RegExp(
    r'\b(chapter|ch\.?|episode|ep\.?|part|volume|vol\.?)'
    r'[\s\-_/:#=?&]*(\d+(?:\.\d+)?)',
    caseSensitive: false,
  );

  static final RegExp _cjkChapterNumber = RegExp(
    r'(?:第\s*)?(\d+(?:\.\d+)?)\s*(?:話|话|章|集|화)',
  );

  static final RegExp _numericLabel = RegExp(r'^\d+(?:\.\d+)?$');

  static final RegExp _leadingNumberLabel = RegExp(
    r'^(\d+(?:\.\d+)?)\s*[.)\]:\-–—]\s*\S',
  );

  static final RegExp _allChaptersLabel = RegExp(
    r'\ball\s+(?:the\s+)?(?:chapters|episodes)\b',
    caseSensitive: false,
  );

  static final RegExp _allChaptersPath = RegExp(
    r'^all-(?:chapters|episodes)/?$',
  );

  /// Links that open the episode list or watch page of a series.
  static final RegExp _watchPageLabel = RegExp(
    r'^(?:'
    r'watch(?:\s+(?:now|online|free|all|all\s+episodes|episodes))?|'
    r'start\s+watching|'
    r'(?:view|see|show|load|browse)\s+(?:all\s+)?(?:the\s+)?episodes?|'
    r'all\s+(?:the\s+)?episodes?|'
    r'episode\s+list|'
    r'episodes'
    r')$',
    caseSensitive: false,
  );

  static final RegExp _episodeLabel = RegExp(
    r'\b(?:episode|ep\.?)\s*\d+',
    caseSensitive: false,
  );

  static final RegExp _episodePathSegment = RegExp(r'^(?:ep|episode)[-_]?\d+$');

  static final RegExp _navigationLabel = RegExp(
    r'^(?:next|previous|prev|first|last|back|newer|older)\b',
    caseSensitive: false,
  );

  static final RegExp _chapterListAncestor = RegExp(
    r'(?:chapter|episode|eplist|chlist|chapters|episodes|\beps?\b)',
    caseSensitive: false,
  );

  /// Ad and analytics frames that are never the page's player.
  static final RegExp _adHost = RegExp(
    r'(?:^|\.)(?:doubleclick|googlesyndication|googleadservices|'
    r'googletagmanager|google-analytics|adservice|adsystem|'
    r'facebook\.com/tr|scorecardresearch|outbrain|taboola)',
    caseSensitive: false,
  );

  static final RegExp _logoName = RegExp(
    r'(^|[/_.-])(logo|icon|favicon|sprite|avatar|emoji|badge|placeholder|'
    r'spacer|blank)([/_.-]|$)',
    caseSensitive: false,
  );

  static final RegExp _videoExtension = RegExp(
    r'\.(m3u8|mpd|mp4|m4v|webm)(?:$|\?)',
    caseSensitive: false,
  );

  static const List<String> _contentScopes = [
    'article',
    'main',
    '[role="main"]',
    '#content',
    '.chapter-content',
    '.chapter-body',
    '.entry-content',
    '.post-content',
    '.novel-content',
    '.reader',
    '.comic',
    '.manga',
  ];

  final ExtractorHttpClient _client;

  @override
  String get id => 'generic-html';

  @override
  String get displayName => 'Generic web page';

  @override
  String get description =>
      'Reads public HTML, chapter links, image lists, and video sources.';

  @override
  bool canHandle(Uri uri) => uri.scheme == 'http' || uri.scheme == 'https';

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw const ExtractorException(
        'Only http and https links are supported.',
      );
    }

    if (_videoExtension.hasMatch(uri.path)) {
      return ExtractedPage(
        url: uri,
        title: _titleFromPath(uri),
        extractorId: id,
        video: ExtractedVideo(url: uri, mimeType: _videoMime(null, uri)),
        kindHint: ExtractedKind.anime,
      );
    }

    final ExtractorResponse response;
    try {
      response = await _client.get(uri);
    } on ExtractorException {
      rethrow;
    } catch (error) {
      throw ExtractorException(
        "Couldn't open that link. Check it and try again.",
        cause: error,
      );
    }

    final base = response.uri;
    final document = html_parser.parse(response.body);
    final extracted = _chapters(document, base);
    final fullListUrl =
        _allChaptersLink(document, base) ??
        (extracted.chapters.isEmpty ? _watchPageLink(document, base) : null);
    if (fullListUrl == null) {
      return _parseDocument(
        document,
        base,
        extracted.chapters,
        hasEpisodeMarkers: extracted.hasEpisodeMarkers,
      );
    }

    final fullList = await _readAllChapters(fullListUrl, extracted);
    return _parseDocument(
      document,
      base,
      fullList.chapters,
      hasEpisodeMarkers: fullList.hasEpisodeMarkers,
    );
  }

  /// Parses already-fetched HTML without loading subresources or running scripts.
  ExtractedPage parseHtml(String body, Uri baseUri, {String? extractorId}) {
    final document = html_parser.parse(body);
    final extracted = _chapters(document, baseUri);
    return _parseDocument(
      document,
      baseUri,
      extracted.chapters,
      hasEpisodeMarkers: extracted.hasEpisodeMarkers,
      extractorId: extractorId,
    );
  }

  ExtractedPage _parseDocument(
    Document document,
    Uri base,
    List<ExtractedChapter> chapters, {
    bool hasEpisodeMarkers = false,
    String? extractorId,
  }) {
    final meta = _metaMap(document);
    final jsonLd = _jsonLdItems(document);

    final title =
        _ldText(jsonLd, const {
          'VideoObject',
          'Movie',
          'TVEpisode',
          'TVSeries',
          'Book',
          'ComicStory',
          'Article',
        }, 'name') ??
        meta['og:title'] ??
        meta['twitter:title'] ??
        _clean(document.querySelector('title')?.text) ??
        _clean(document.querySelector('h1')?.text) ??
        base.host;

    final description =
        _ldText(jsonLd, const {
          'VideoObject',
          'Movie',
          'TVEpisode',
          'TVSeries',
          'Book',
          'ComicStory',
          'Article',
        }, 'description') ??
        meta['og:description'] ??
        meta['twitter:description'] ??
        meta['description'];

    final author =
        _ldText(jsonLd, const {
          'VideoObject',
          'Movie',
          'TVEpisode',
          'Book',
          'ComicStory',
          'Article',
        }, 'author') ??
        meta['author'] ??
        meta['article:author'];

    final cover =
        _ldImage(jsonLd, const {
          'VideoObject',
          'Movie',
          'TVEpisode',
          'TVSeries',
          'Book',
          'ComicStory',
          'Article',
        }, base) ??
        _resolve(
          meta['og:image'] ??
              meta['og:image:url'] ??
              meta['twitter:image'] ??
              meta['twitter:image:src'] ??
              document
                  .querySelector('link[rel="image_src"]')
                  ?.attributes['href'],
          base,
        );

    final siteName =
        meta['og:site_name'] ??
        meta['application-name'] ??
        _clean(
          document
              .querySelector('meta[name="twitter:site"]')
              ?.attributes['content'],
        ) ??
        base.host.replaceFirst(RegExp(r'^www\.'), '');

    final imageUrls = _images(document, base);
    final video = _videoFromJsonLd(jsonLd, base) ?? _video(document, base);
    final text = _text(document);
    final schemaTypes = _schemaTypes(jsonLd);

    return ExtractedPage(
      url: base,
      title: title,
      extractorId: extractorId ?? id,
      coverUrl: cover,
      description: _clean(description),
      author: _clean(author),
      siteName: siteName,
      chapters: chapters,
      imageUrls: imageUrls,
      video: video,
      textContent: text,
      kindHint: _kindHintFor(chapters, hasEpisodeMarkers),
      schemaTypes: schemaTypes,
      embedUrls: _embeds(document, base),
    );
  }

  // --- metadata --------------------------------------------------------------

  Map<String, String> _metaMap(Document document) {
    final result = <String, String>{};
    for (final element in document.querySelectorAll('meta')) {
      final key =
          element.attributes['property'] ??
          element.attributes['name'] ??
          element.attributes['itemprop'];
      final content = element.attributes['content'];
      if (key == null || content == null) {
        continue;
      }
      final value = content.trim();
      if (value.isEmpty) {
        continue;
      }
      result.putIfAbsent(key.toLowerCase(), () => value);
    }
    return result;
  }

  List<Map<String, Object?>> _jsonLdItems(Document document) {
    final items = <Map<String, Object?>>[];
    for (final script in document.querySelectorAll(
      'script[type="application/ld+json"]',
    )) {
      final raw = script.text.trim();
      if (raw.isEmpty) {
        continue;
      }
      try {
        _collectJsonLd(jsonDecode(raw), items);
      } on FormatException {
        // Skip malformed blocks; the rest of the page may still be useful.
      }
    }
    return items;
  }

  void _collectJsonLd(Object? value, List<Map<String, Object?>> out) {
    if (value is List) {
      for (final entry in value) {
        _collectJsonLd(entry, out);
      }
      return;
    }

    if (value is! Map) {
      return;
    }

    final item = Map<String, Object?>.from(value);
    out.add(item);
    final graph = item['@graph'];
    if (graph is List) {
      for (final entry in graph) {
        _collectJsonLd(entry, out);
      }
    }
  }

  Map<String, Object?>? _ldItem(
    List<Map<String, Object?>> items,
    Set<String> types, {
    String? field,
  }) {
    for (final item in items) {
      final typesValue = item['@type'];
      final itemTypes = switch (typesValue) {
        String value => [value],
        List value => value.whereType<String>(),
        _ => const <String>[],
      };
      final matchesType = itemTypes.any(types.contains);
      final hasField = field == null || item[field] != null;
      if (matchesType && hasField) {
        return item;
      }
    }
    return null;
  }

  String? _ldText(
    List<Map<String, Object?>> items,
    Set<String> types,
    String field,
  ) {
    final item = _ldItem(items, types, field: field);
    return item == null ? null : _textValue(item[field]);
  }

  Uri? _ldImage(List<Map<String, Object?>> items, Set<String> types, Uri base) {
    final item = _ldItem(items, types, field: 'image');
    return item == null ? null : _imageValue(item['image'], base);
  }

  String? _textValue(Object? value) {
    if (value is String) {
      return _clean(value);
    }
    if (value is Map) {
      return _textValue(value['name'] ?? value['@id']);
    }
    if (value is List) {
      for (final entry in value) {
        final text = _textValue(entry);
        if (text != null && text.isNotEmpty) {
          return text;
        }
      }
    }
    return null;
  }

  Uri? _imageValue(Object? value, Uri base) {
    if (value is String) {
      return _resolve(value, base);
    }
    if (value is Map) {
      return _imageValue(value['url'] ?? value['@id'], base);
    }
    if (value is List) {
      for (final entry in value) {
        final url = _imageValue(entry, base);
        if (url != null) {
          return url;
        }
      }
    }
    return null;
  }

  List<String> _schemaTypes(List<Map<String, Object?>> items) {
    final types = <String>{};
    for (final item in items) {
      final value = item['@type'];
      if (value is String) {
        types.add(value);
      } else if (value is List) {
        types.addAll(value.whereType<String>());
      }
    }
    return types.toList(growable: false);
  }

  // --- media -----------------------------------------------------------------

  List<String> _images(Document document, Uri base) {
    var images = <Element>[];
    for (final selector in _contentScopes) {
      final found = document.querySelectorAll(selector);
      if (found.isNotEmpty) {
        images = [for (final scope in found) ...scope.querySelectorAll('img')];
        break;
      }
    }
    if (images.isEmpty) {
      images = document.querySelectorAll('img');
    }

    final seen = <String>{};
    for (final image in images) {
      final source = _imageSource(image);
      final resolved = _resolve(source, base);
      if (resolved == null) {
        continue;
      }
      if (resolved.scheme != 'http' && resolved.scheme != 'https') {
        continue;
      }
      if (_logoName.hasMatch(resolved.path)) {
        continue;
      }
      seen.add(resolved.toString());
      if (seen.length >= 500) {
        break;
      }
    }
    return seen.toList(growable: false);
  }

  String? _imageSource(Element image) {
    for (final attribute in const [
      'data-src',
      'data-lazy-src',
      'data-original',
      'data-url',
      'src',
    ]) {
      final value = image.attributes[attribute]?.trim();
      if (value != null && value.isNotEmpty && !value.startsWith('data:')) {
        return value;
      }
    }

    final srcset =
        image.attributes['srcset'] ?? image.attributes['data-srcset'];
    if (srcset == null) {
      return null;
    }
    final first = srcset.split(',').first.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? null : first;
  }

  ExtractedVideo? _videoFromJsonLd(List<Map<String, Object?>> items, Uri base) {
    final item =
        _ldItem(items, const {
          'VideoObject',
          'Movie',
          'TVEpisode',
        }, field: 'contentUrl') ??
        _ldItem(items, const {
          'VideoObject',
          'Movie',
          'TVEpisode',
        }, field: 'embedUrl');
    if (item == null) {
      return null;
    }

    final raw = item['contentUrl'] ?? item['embedUrl'];
    final url = _resolve(_textValue(raw), base);
    if (url == null || !_videoExtension.hasMatch(url.path)) {
      return null;
    }
    return ExtractedVideo(url: url, mimeType: _videoMime(null, url));
  }

  ExtractedVideo? _video(Document document, Uri base) {
    const metaKeys = [
      'og:video:url',
      'og:video:secure_url',
      'og:video',
      'twitter:player:stream',
    ];

    for (final key in metaKeys) {
      final element = document.querySelector(
        'meta[property="$key"], meta[name="$key"]',
      );
      final raw = element?.attributes['content'];
      final url = _resolve(raw, base);
      if (url != null && _videoExtension.hasMatch(url.path)) {
        return ExtractedVideo(url: url, mimeType: _videoMime(null, url));
      }
    }

    final elements = document.querySelectorAll(
      'video[src], video source[src], source[src]',
    );
    for (final element in elements) {
      final raw = element.attributes['src'];
      final url = _resolve(raw, base);
      if (url == null) {
        continue;
      }
      final type = element.attributes['type'];
      final mime = _videoMime(type, url);
      if (mime == null) {
        continue;
      }
      return ExtractedVideo(url: url, mimeType: mime);
    }

    return null;
  }

  /// Embedded players that cannot be played in-app but mean the page is an
  /// episode worth opening in the browser.
  List<Uri> _embeds(Document document, Uri base) {
    final seen = <String>{};
    final embeds = <Uri>[];

    void add(String? raw) {
      final url = _resolve(raw, base);
      if (url == null || (url.scheme != 'http' && url.scheme != 'https')) {
        return;
      }
      if (_adHost.hasMatch(url.host)) {
        return;
      }
      if (seen.add(url.toString())) {
        embeds.add(url);
      }
    }

    for (final frame in document.querySelectorAll('iframe[src]')) {
      add(frame.attributes['src']);
    }
    for (final key in const ['og:video:url', 'twitter:player']) {
      final element = document.querySelector(
        'meta[property="$key"], meta[name="$key"]',
      );
      add(element?.attributes['content']);
    }

    return embeds.take(10).toList(growable: false);
  }

  String? _videoMime(String? declared, Uri url) {
    final lowerType = declared?.toLowerCase();
    if (lowerType != null && lowerType.startsWith('video/')) {
      return declared;
    }
    if (lowerType == 'application/x-mpegurl' ||
        lowerType == 'application/vnd.apple.mpegurl') {
      return 'application/x-mpegURL';
    }
    if (lowerType == 'application/dash+xml') {
      return 'application/dash+xml';
    }

    final path = url.path.toLowerCase();
    if (path.endsWith('.m3u8')) {
      return 'application/x-mpegURL';
    }
    if (path.endsWith('.mpd')) {
      return 'application/dash+xml';
    }
    if (path.endsWith('.mp4') || path.endsWith('.m4v')) {
      return 'video/mp4';
    }
    if (path.endsWith('.webm')) {
      return 'video/webm';
    }
    return null;
  }

  // --- text and chapters -----------------------------------------------------

  Uri? _allChaptersLink(Document document, Uri base) {
    final seriesPath = base.path.endsWith('/') ? base.path : '${base.path}/';
    for (final anchor in document.querySelectorAll('a[href]')) {
      final label = _clean(anchor.text) ?? _clean(anchor.attributes['title']);
      if (label == null || !_allChaptersLabel.hasMatch(label)) continue;

      final url = _resolve(anchor.attributes['href'], base);
      if (url == null ||
          url.scheme != base.scheme ||
          url.host != base.host ||
          url.port != base.port ||
          url.userInfo.isNotEmpty ||
          !url.path.startsWith(seriesPath) ||
          !_allChaptersPath.hasMatch(url.path.substring(seriesPath.length))) {
        continue;
      }
      return url.removeFragment();
    }
    return null;
  }

  Uri? _watchPageLink(Document document, Uri base) {
    for (final anchor in document.querySelectorAll('a[href]')) {
      final rawLabel =
          _clean(anchor.text) ??
          _clean(anchor.attributes['title']) ??
          _clean(anchor.attributes['aria-label']);
      if (rawLabel == null) {
        continue;
      }
      final label = rawLabel
          .toLowerCase()
          .replaceAll(RegExp(r'[^\w\s]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (!_watchPageLabel.hasMatch(label)) {
        continue;
      }

      final url = _resolve(anchor.attributes['href'], base);
      if (url == null ||
          (url.scheme != 'http' && url.scheme != 'https') ||
          url.scheme != base.scheme ||
          url.host != base.host ||
          url.port != base.port ||
          url.userInfo.isNotEmpty ||
          _videoExtension.hasMatch(url.path) ||
          url.removeFragment() == base.removeFragment() ||
          !_sameTitlePage(base, url)) {
        continue;
      }
      return url.removeFragment();
    }
    return null;
  }

  /// Avoids following site-wide "Watch" links that belong to another title.
  bool _sameTitlePage(Uri base, Uri target) {
    const genericSegments = {
      'anime',
      'manga',
      'novel',
      'series',
      'watch',
      'read',
      'episode',
      'episodes',
      'chapter',
      'chapters',
      'en',
      'it',
      'de',
      'fr',
      'es',
      'pt',
      'pl',
      'ru',
      'jp',
    };
    final baseSegments = base.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    final targetSegments = target.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList(growable: false);
    if (baseSegments.isEmpty || targetSegments.isEmpty) {
      return false;
    }
    String trimmedPath(Uri uri) {
      var path = uri.path;
      while (path.length > 1 && path.endsWith('/')) {
        path = path.substring(0, path.length - 1);
      }
      return path;
    }

    final basePath = trimmedPath(base);
    final targetPath = trimmedPath(target);
    if (targetPath.startsWith('$basePath/') ||
        basePath.startsWith('$targetPath/')) {
      return true;
    }
    return baseSegments.any(
      (segment) =>
          segment.length >= 2 &&
          !genericSegments.contains(segment.toLowerCase()) &&
          targetSegments.contains(segment),
    );
  }

  /// Episode links are strong enough to pick the player over image/text
  /// heuristics on sites without structured metadata.
  ExtractedKind? _kindHintFor(
    List<ExtractedChapter> chapters,
    bool hasEpisodeMarkers,
  ) {
    if (chapters.isEmpty) {
      return null;
    }
    if (hasEpisodeMarkers) {
      return ExtractedKind.anime;
    }
    final labelledEpisodes = chapters
        .where((chapter) => _episodeLabel.hasMatch(chapter.title))
        .length;
    final urlEpisodes = chapters
        .where((chapter) => _hasEpisodeUrl(chapter.url))
        .length;
    if (labelledEpisodes == 0 && urlEpisodes < chapters.length) {
      return null;
    }
    return ExtractedKind.anime;
  }

  bool _hasEpisodeUrl(Uri uri) {
    final keys = uri.queryParameters.keys.map((key) => key.toLowerCase());
    if (keys.any(
      (key) => key == 'ep' || key == 'episode' || key == 'episode-number',
    )) {
      return true;
    }
    for (final segment in uri.pathSegments) {
      final lower = segment.toLowerCase();
      if (lower == 'watch' ||
          lower == 'episode' ||
          lower == 'episodes' ||
          _episodePathSegment.hasMatch(lower)) {
        return true;
      }
    }
    return false;
  }

  Future<_ChapterExtraction> _readAllChapters(
    Uri url,
    _ChapterExtraction initial,
  ) async {
    final chapters = initial.chapters;
    final ExtractorResponse response;
    try {
      response = await _client.get(url);
    } on ExtractorException {
      // The ordinary series page is still useful if the full list is offline.
      return initial;
    }
    final finalUrl = response.uri;
    if (finalUrl.scheme != url.scheme ||
        finalUrl.host != url.host ||
        finalUrl.port != url.port ||
        finalUrl.path != url.path) {
      return initial;
    }

    final parsed = _chapters(html_parser.parse(response.body), finalUrl);
    final fullList = parsed.chapters;
    final byUrl = {for (final chapter in chapters) chapter.url: chapter};
    for (final chapter in fullList) {
      if (chapter.thumbnailUrl != null ||
          byUrl[chapter.url]?.thumbnailUrl == null) {
        byUrl[chapter.url] = chapter;
      }
    }
    return _ChapterExtraction(
      _sortChapters(byUrl.values),
      hasEpisodeMarkers: initial.hasEpisodeMarkers || parsed.hasEpisodeMarkers,
    );
  }

  String? _text(Document document) {
    Element? scope;
    for (final selector in _contentScopes) {
      final found = document.querySelector(selector);
      if (found != null) {
        scope = found;
        break;
      }
    }
    scope ??= document.body;
    if (scope == null) {
      return null;
    }

    for (final element in scope.querySelectorAll(
      'script, style, noscript, nav, header, footer, aside, form',
    )) {
      element.remove();
    }

    final text = _clean(scope.text);
    if (text == null || text.length < 80) {
      return null;
    }
    return text.length > 100000 ? text.substring(0, 100000) : text;
  }

  _ChapterExtraction _chapters(Document document, Uri base) {
    final byUrl = <String, ExtractedChapter>{};
    final episodeKeys = <String>{};

    void addChapter(Element node, String? href, String? label) {
      if (href == null ||
          href.startsWith('#') ||
          label == null ||
          label.length > 200) {
        return;
      }
      if (_navigationLabel.hasMatch(label)) {
        return;
      }

      final number = _chapterNumberFor(node, label, href);
      if (number == null) {
        return;
      }

      final url = _resolve(href, base);
      if (url == null ||
          (url.scheme != 'http' && url.scheme != 'https') ||
          url.removeFragment() == base.removeFragment()) {
        return;
      }

      final image = node.querySelector('img');
      final thumbnail = _resolve(
        node.attributes['data-thumbnail'] ??
            (image == null ? null : _imageSource(image)),
        base,
      );
      final thumbnailUrl =
          thumbnail != null &&
              (thumbnail.scheme == 'http' || thumbnail.scheme == 'https') &&
              thumbnail.host.isNotEmpty &&
              !_logoName.hasMatch(thumbnail.path)
          ? thumbnail
          : null;
      final key = url.toString();
      if (_isEpisodeAnchor(node, label, url)) {
        episodeKeys.add(key);
      }
      final existing = byUrl[key];
      if (existing == null ||
          (existing.thumbnailUrl == null && thumbnailUrl != null)) {
        byUrl[key] = ExtractedChapter(
          title: existing?.title ?? label,
          url: url,
          number: existing?.number ?? number,
          thumbnailUrl: thumbnailUrl,
        );
      }
    }

    for (final anchor in document.querySelectorAll(
      'a[href], a[data-href], a[data-url]',
    )) {
      addChapter(
        anchor,
        anchor.attributes['href'] ??
            anchor.attributes['data-href'] ??
            anchor.attributes['data-url'],
        _linkLabel(anchor),
      );
    }

    // Some readers list chapters in a <select> instead of anchors.
    for (final option in document.querySelectorAll('select option[value]')) {
      final value = option.attributes['value']!.trim();
      // A bare ID or number is not a chapter URL.
      if (!value.contains('/')) continue;
      addChapter(
        option,
        value,
        _clean(option.text) ?? _clean(option.attributes['label']),
      );
    }

    final chapters = _sortChapters(byUrl.values);
    return _ChapterExtraction(
      chapters,
      hasEpisodeMarkers:
          chapters.isNotEmpty && episodeKeys.length * 2 >= chapters.length,
    );
  }

  bool _isEpisodeAnchor(Element anchor, String label, Uri url) {
    if (_hasEpisodeUrl(url) || _episodeLabel.hasMatch(label)) {
      return true;
    }
    for (final attribute in const [
      'data-episode',
      'data-episode-number',
      'data-ep',
    ]) {
      final value = _clean(anchor.attributes[attribute]);
      if (value != null && value.isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  List<ExtractedChapter> _sortChapters(Iterable<ExtractedChapter> entries) {
    final chapters = entries.toList(growable: false);
    final allNumbered =
        chapters.length > 1 &&
        chapters.every(
          (chapter) => double.tryParse(chapter.number ?? '') != null,
        );
    if (allNumbered) {
      chapters.sort((a, b) {
        final left = double.parse(a.number!);
        final right = double.parse(b.number!);
        return left.compareTo(right);
      });
    }

    return chapters;
  }

  String? _linkLabel(Element anchor) {
    final text = _clean(anchor.text);
    if (text != null && text.length <= 200) {
      return text;
    }
    // Card-style links wrap a heading plus a long synopsis; prefer the
    // concise heading instead of rejecting the whole link.
    for (final selector in const ['h1', 'h2', 'h3', 'h4', 'h5', 'h6']) {
      final heading = _clean(anchor.querySelector(selector)?.text);
      if (heading != null && heading.length <= 200) {
        return heading;
      }
    }
    for (final attribute in const ['title', 'aria-label']) {
      final value = _clean(anchor.attributes[attribute]);
      if (value != null && value.length <= 200) {
        return value;
      }
    }
    final imageAlt = _clean(anchor.querySelector('img')?.attributes['alt']);
    if (imageAlt != null && imageAlt.length <= 200) {
      return imageAlt;
    }
    return text;
  }

  String? _chapterNumberFor(Element anchor, String label, String href) {
    for (final attribute in const [
      'data-episode',
      'data-episode-number',
      'data-ep',
      'data-chapter',
      'data-chapter-number',
      'data-ch',
      'data-number',
    ]) {
      final value = _clean(anchor.attributes[attribute]);
      if (value == null) {
        continue;
      }
      if (_numericLabel.hasMatch(value)) {
        return value;
      }
      final match = _chapterNumber.firstMatch(value);
      if (match != null) {
        return match.group(2);
      }
    }

    final parsed = Uri.tryParse(href);
    if (parsed != null) {
      for (final entry in parsed.queryParameters.entries) {
        final key = entry.key.toLowerCase();
        if (key != 'ep' &&
            key != 'episode' &&
            key != 'episode-number' &&
            key != 'chapter' &&
            key != 'ch' &&
            key != 'chap' &&
            key != 'part') {
          continue;
        }
        final value = entry.value.trim();
        if (_numericLabel.hasMatch(value)) {
          return value;
        }
        final match = _chapterNumber.firstMatch(value);
        if (match != null) {
          return match.group(2);
        }
      }
    }

    final named =
        _chapterNumber.firstMatch(label) ?? _chapterNumber.firstMatch(href);
    if (named != null) {
      return named.group(2);
    }

    final cjk =
        _cjkChapterNumber.firstMatch(label) ??
        _cjkChapterNumber.firstMatch(href);
    if (cjk != null) {
      return cjk.group(1);
    }

    // Many sites label chapter links with just "1", "2", … inside a list.
    if (!_inChapterList(anchor)) {
      return null;
    }
    if (_numericLabel.hasMatch(label)) {
      return label;
    }
    final leading = _leadingNumberLabel.firstMatch(label);
    if (leading != null) {
      return leading.group(1);
    }

    final segments = parsed?.pathSegments ?? const <String>[];
    if (segments.isEmpty) {
      return null;
    }
    final last = segments.last.replaceFirst(RegExp(r'\.[a-zA-Z]\w*$'), '');
    return _numericLabel.hasMatch(last) ? last : null;
  }

  bool _inChapterList(Element anchor) {
    var node = anchor.parent;
    for (var depth = 0; node != null && depth < 4; depth++) {
      final dataAttributes = node.attributes.keys
          .whereType<String>()
          .where((key) => key.startsWith('data-'))
          .join(' ');
      final marker = '${node.id} ${node.className} $dataAttributes';
      if (_chapterListAncestor.hasMatch(marker)) {
        return true;
      }

      if (node.localName == 'ul' || node.localName == 'ol') {
        final numericLinks = node
            .querySelectorAll('a[href]')
            .where((link) => _numericLabel.hasMatch(_clean(link.text) ?? ''))
            .take(2);
        if (numericLinks.length == 2) {
          return true;
        }
      }

      node = node.parent;
    }
    return false;
  }

  // --- helpers ---------------------------------------------------------------

  Uri? _resolve(String? raw, Uri base) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.startsWith('data:') || trimmed.startsWith('javascript:')) {
      return null;
    }
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null) {
      return null;
    }
    return base.resolveUri(parsed);
  }

  String? _clean(String? value) {
    if (value == null) {
      return null;
    }
    final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  String _titleFromPath(Uri uri) {
    final segments = uri.pathSegments.where((segment) => segment.isNotEmpty);
    if (segments.isEmpty) {
      return uri.host;
    }
    final name = segments.last.replaceAll(RegExp(r'\.[^.]+$'), '');
    final words = Uri.decodeComponent(name)
        .replaceAll(RegExp(r'[-_]+'), ' ')
        .trim();
    return words.isEmpty ? uri.host : words;
  }
}
