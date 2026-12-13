import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/services/browser_page_snapshot.dart';

void main() {
  const script = browserPageSnapshotScript;

  test('the capture script never copies cookies or storage', () {
    expect(script, isNot(contains('document.cookie')));
    expect(script, isNot(contains('localStorage')));
    expect(script, isNot(contains('sessionStorage')));
    expect(script, isNot(contains('password')));
  });

  test('a capture becomes a compact html page', () {
    final capture = jsonEncode({
      'url': 'https://example.com/manga/lantern/chapter-4',
      'title': 'Chapter 4 <Lanterns>',
      'metas': {'og:site_name': 'Example Stories', 'og:description': 'A & B'},
      'jsonLd': ['{"@type":"ComicStory","name":"Chapter 4"}'],
      'text': 'The lanterns were still warm.',
      'links': [
        {'href': 'https://example.com/manga/lantern/5', 'text': 'Next'},
      ],
      'options': [
        {
          'href': 'https://example.com/manga/lantern/6',
          'text': 'Chapter 6',
          'chapterList': true,
        },
      ],
      'images': [
        {'src': 'https://example.com/pages/1.jpg', 'alt': 'Page 1'},
      ],
      'videos': [
        {'src': 'https://example.com/episode.mp4', 'type': 'video/mp4'},
      ],
      'iframes': ['https://player.example/embed/1'],
    });

    final snapshot = BrowserPageSnapshot.fromCapture(
      capture,
      fallbackUrl: Uri.parse('https://example.com/fallback'),
    );

    expect(snapshot.hasContent, isTrue);
    expect(snapshot.url.path, '/manga/lantern/chapter-4');
    expect(snapshot.html, contains('Chapter 4 &lt;Lanterns&gt;'));
    expect(snapshot.html, contains('Example Stories'));
    expect(snapshot.html, contains('A &amp; B'));
    expect(snapshot.html, contains('application/ld+json'));
    expect(snapshot.html, contains('https://example.com/pages/1.jpg'));
    expect(snapshot.html, contains('https://example.com/episode.mp4'));
    expect(snapshot.html, contains('https://player.example/embed/1'));
    expect(snapshot.html, contains('Next'));
    expect(snapshot.html, contains('<select class="chapter-list">'));
    expect(snapshot.html, contains('Chapter 6'));
  });

  test('a bad capture url keeps the requested address', () {
    final snapshot = BrowserPageSnapshot.fromCapture(
      jsonEncode({'url': 'not a web link', 'title': 'Untitled'}),
      fallbackUrl: Uri.parse('https://example.com/manga/lantern'),
    );

    expect(snapshot.url, Uri.parse('https://example.com/manga/lantern'));
  });

  test('non-object captures are rejected', () {
    expect(
      () => BrowserPageSnapshot.fromCapture(
        '<html></html>',
        fallbackUrl: Uri.parse('https://example.com'),
      ),
      throwsFormatException,
    );
  });

  test('an empty capture is treated as unusable', () {
    final snapshot = BrowserPageSnapshot.fromCapture(
      jsonEncode({'url': 'https://example.com', 'title': ''}),
      fallbackUrl: Uri.parse('https://example.com'),
    );

    expect(snapshot.hasContent, isFalse);
  });
}
