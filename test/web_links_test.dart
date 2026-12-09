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
}
