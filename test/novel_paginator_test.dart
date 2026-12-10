import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/features/reader/presentation/novel_paginator.dart';

void main() {
  test('short chapters stay on one page', () {
    final pages = paginateNovelText('A small chapter.', targetLength: 100);

    expect(pages, ['A small chapter.']);
  });

  test('long chapters split at paragraph edges', () {
    final text = List.generate(
      4,
      (index) => 'Paragraph $index. ${'The lantern glowed softly. ' * 6}',
    ).join('\n\n');

    final pages = paginateNovelText(text, targetLength: 160);

    expect(pages.length, greaterThan(1));
    for (final page in pages) {
      expect(page.length, lessThanOrEqualTo(160));
      expect(page.trim(), isNotEmpty);
    }

    final originalWords = text.split(RegExp(r'\s+'));
    final pageWords = pages.expand((page) => page.split(RegExp(r'\s+')));
    expect(pageWords.join(' '), originalWords.join(' ').trim());
  });

  test('an oversized paragraph is split at word boundaries', () {
    final text = List.filled(120, 'word').join(' ');

    final pages = paginateNovelText(text, targetLength: 100);

    expect(pages.length, greaterThan(1));
    for (final page in pages) {
      expect(page.length, lessThanOrEqualTo(100));
      expect(page.endsWith('word'), isTrue);
    }
  });

  test('blank text becomes one empty page', () {
    expect(paginateNovelText('   '), ['']);
  });
}
