import 'dart:convert';

/// A compact, read-only copy of the page open in the in-app browser.
///
/// The capture is built in the page itself with [browserPageSnapshotScript],
/// then turned into a small HTML document so the normal extractor rules can
/// read it. Cookies, storage, form values, and anything typed into the page are
/// never copied.
class BrowserPageSnapshot {
  const BrowserPageSnapshot({required this.url, required this.html});

  final Uri url;
  final String html;

  /// Captures shorter than this are treat as empty and retried over HTTP.
  bool get hasContent => html.trim().length > 120;

  /// Builds a snapshot from the JSON string returned by the capture script.
  ///
  /// Throws a [FormatException] when the capture is not a usable object.
  factory BrowserPageSnapshot.fromCapture(
    Object? capture, {
    required Uri fallbackUrl,
  }) {
    final decoded = switch (capture) {
      String value => jsonDecode(value),
      _ => capture,
    };
    if (decoded is! Map) {
      throw const FormatException(
        'The browser did not return a page snapshot.',
      );
    }

    final url = _webUri(decoded['url'], fallbackUrl);

    return BrowserPageSnapshot(url: url, html: _buildHtml(decoded, url));
  }
}

/// Runs in the live page and returns one JSON string.
///
/// The payload is deliberately capped: long article text, chapter links,
/// images, and player frames, nothing else.
const String browserPageSnapshotScript = r'''
(() => {
  const cap = (value, limit) => value == null ? '' : String(value).slice(0, limit);
  const metas = Object.create(null);
  let metaCount = 0;
  document.querySelectorAll('meta[property], meta[name]').forEach((meta) => {
    const key = meta.getAttribute('property') || meta.getAttribute('name');
    const content = meta.getAttribute('content');
    if (key && key.length <= 100 && content && metaCount < 50) {
      const normalized = key.toLowerCase();
      if (!(normalized in metas)) {
        metas[normalized] = cap(content, 2000);
        metaCount++;
      }
    }
  });
  const jsonLd = [];
  document.querySelectorAll('script[type="application/ld+json"]').forEach((node) => {
    const text = node.textContent || '';
    if (jsonLd.length < 8 && text.trim().length > 1 && text.length < 60000) {
      jsonLd.push(text);
    }
  });
  const links = [];
  document.querySelectorAll('a[href]').forEach((anchor) => {
    if (links.length >= 3000) return;
    const text = cap((anchor.textContent || '').trim(), 160);
    if (!text || !anchor.href || anchor.href.length > 2048) return;
    links.push({href: anchor.href, text: text});
  });
  const options = [];
  document.querySelectorAll('select option[value]').forEach((option) => {
    if (options.length >= 3000) return;
    const text = cap((option.textContent || '').trim(), 160);
    const value = option.getAttribute('value');
    if (!text || !value || !value.includes('/') || value.length > 2048) return;
    const select = option.closest('select');
    const marker = select ? `${select.id} ${select.className}` : '';
    options.push({
      href: value,
      text: text,
      chapterList: /chapter|episode|eplist|chlist/i.test(marker)
    });
  });
  const images = [];
  document.querySelectorAll('img').forEach((image) => {
    if (images.length >= 200) return;
    const src = image.currentSrc || image.src;
    if (!src) return;
    images.push({src: cap(src, 1000), alt: cap(image.alt, 200)});
  });
  const videos = [];
  document.querySelectorAll('video[src], video source[src], source[src]').forEach((node) => {
    if (videos.length >= 20 || !node.src) return;
    videos.push({src: cap(node.src, 1000), type: cap(node.type, 100)});
  });
  const iframes = [];
  document.querySelectorAll('iframe[src]').forEach((frame) => {
    if (iframes.length >= 20 || !frame.src) return;
    iframes.push(cap(frame.src, 1000));
  });
  const scope = document.querySelector(
    'article, main, [role="main"], .chapter-body, .chapter-content, ' +
    '.entry-content, .post-content, .novel-content, .reader, .comic, .manga'
  );
  const text = cap(
    scope ? scope.innerText : (document.body ? document.body.innerText : ''),
    60000
  );
  return JSON.stringify({
    url: location.href,
    title: cap(document.title, 500),
    metas: metas,
    jsonLd: jsonLd,
    text: text,
    links: links,
    options: options,
    images: images,
    videos: videos,
    iframes: iframes
  });
})()
''';

Uri _webUri(Object? raw, Uri fallbackUrl) {
  final parsed = raw is String ? Uri.tryParse(raw) : null;
  if (parsed != null &&
      (parsed.scheme == 'http' || parsed.scheme == 'https') &&
      parsed.host.isNotEmpty) {
    return parsed;
  }
  return fallbackUrl;
}

String _buildHtml(Map<Object?, Object?> capture, Uri base) {
  final buffer = StringBuffer('<!doctype html><html><head>');

  void writeMeta(String key, Object? value) {
    final content = value is String ? value.trim() : '';
    if (content.isEmpty) {
      return;
    }
    buffer
      ..write('<meta property="')
      ..write(_escape(key))
      ..write('" content="')
      ..write(_escape(content))
      ..write('">');
  }

  final title = capture['title'];
  if (title is String && title.trim().isNotEmpty) {
    buffer
      ..write('<title>')
      ..write(_escape(title.trim()))
      ..write('</title>');
  }

  final metas = capture['metas'];
  if (metas is Map) {
    for (final entry in metas.entries) {
      writeMeta(
        entry.key is String ? entry.key as String : entry.key.toString(),
        entry.value,
      );
    }
  }

  final jsonLd = capture['jsonLd'];
  if (jsonLd is List) {
    for (final item in jsonLd) {
      if (item is String && item.trim().isNotEmpty) {
        buffer
          ..write('<script type="application/ld+json">')
          ..write(item.replaceAll('</', r'<\/'))
          ..write('</script>');
      }
    }
  }

  buffer.write('</head><body>');

  final text = capture['text'];
  if (text is String && text.trim().isNotEmpty) {
    buffer
      ..write('<article>')
      ..write(_escape(text))
      ..write('</article>');
  }

  final images = capture['images'];
  if (images is List) {
    for (final image in images) {
      if (image is! Map) continue;
      final src = image['src'];
      if (src is! String || src.trim().isEmpty) continue;
      buffer
        ..write('<img src="')
        ..write(_escape(src.trim()))
        ..write('" alt="')
        ..write(_escape(image['alt'] is String ? image['alt'] as String : ''))
        ..write('">');
    }
  }

  final links = capture['links'];
  if (links is List) {
    buffer.write('<nav><ul>');
    for (final link in links) {
      if (link is! Map) continue;
      final href = link['href'];
      final label = link['text'];
      if (href is! String || label is! String) continue;
      buffer
        ..write('<li><a href="')
        ..write(_escape(href))
        ..write('">')
        ..write(_escape(label))
        ..write('</a></li>');
    }
    buffer.write('</ul></nav>');
  }

  final options = capture['options'];
  if (options is List && options.isNotEmpty) {
    for (final option in options) {
      if (option is! Map) continue;
      final href = option['href'];
      final label = option['text'];
      if (href is! String || label is! String) continue;
      buffer
        ..write(
          option['chapterList'] == true
              ? '<select class="chapter-list">'
              : '<select>',
        )
        ..write('<option value="')
        ..write(_escape(href))
        ..write('">')
        ..write(_escape(label))
        ..write('</option></select>');
    }
  }

  final videos = capture['videos'];
  if (videos is List) {
    for (final video in videos) {
      if (video is! Map) continue;
      final src = video['src'];
      if (src is! String || src.trim().isEmpty) continue;
      final type = video['type'];
      buffer.write('<video src="');
      buffer.write(_escape(src.trim()));
      buffer.write('"');
      if (type is String && type.trim().isNotEmpty) {
        buffer.write(' type="');
        buffer.write(_escape(type.trim()));
        buffer.write('"');
      }
      buffer.write('></video>');
    }
  }

  final iframes = capture['iframes'];
  if (iframes is List) {
    for (final frame in iframes) {
      if (frame is! String || frame.trim().isEmpty) continue;
      buffer
        ..write('<iframe src="')
        ..write(_escape(frame.trim()))
        ..write('"></iframe>');
    }
  }

  buffer.write('</body></html>');
  return buffer.toString();
}

String _escape(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}
