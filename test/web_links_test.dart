import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/utils/web_links.dart';

void main() {
  group('normalizeWebUri', () {
    test('keeps full https links', () {
      expect(
        normalizeWebUri('https://example.com/story/1?ref=home'),
        Uri.parse('https://example.com/story/1?ref=home'),
      );
    });

    test('adds https to bare hosts', () {
      expect(
        normalizeWebUri('example.com/story'),
        Uri.parse('https://example.com/story'),
      );
    });

    test('trims surrounding whitespace', () {
      expect(
        normalizeWebUri('  https://example.com  '),
        Uri.parse('https://example.com'),
      );
    });

    test('accepts plain http links', () {
      expect(
        normalizeWebUri('http://example.com'),
        Uri.parse('http://example.com'),
      );
    });

    test('rejects empty, spaced, and non-web input', () {
      expect(normalizeWebUri(''), isNull);
      expect(normalizeWebUri('   '), isNull);
      expect(normalizeWebUri('not a link'), isNull);
      expect(normalizeWebUri('file:///etc/passwd'), isNull);
      expect(normalizeWebUri('javascript:alert(1)'), isNull);
      expect(normalizeWebUri('https://'), isNull);
    });
  });

  group('webUriFromText', () {
    test('finds a link in shared text with punctuation around it', () {
      expect(
        webUriFromText('Look at this: https://example.com/story/1!'),
        Uri.parse('https://example.com/story/1'),
      );
    });

    test('keeps a bare link unchanged', () {
      expect(
        webUriFromText('example.com/story'),
        Uri.parse('https://example.com/story'),
      );
    });

    test('returns null when the text has no web address', () {
      expect(webUriFromText('just a note'), isNull);
      expect(webUriFromText('mailto:hi@example.com'), isNull);
    });
  });

  group('browseLocationFor', () {
    test('encodes the URL in the query string', () {
      expect(
        browseLocationFor(Uri.parse('https://example.com/a?b=c&d=e')),
        '/browse?url=https%3A%2F%2Fexample.com%2Fa%3Fb%3Dc%26d%3De',
      );
    });
  });
}
