import 'package:animediabrah_extractors/animediabrah_extractors.dart';

/// Whether a page is a title/listing page or a chapter/reader page.
enum PageRole { series, chapter, unknown }

/// The role detector's answer, with the signals that produced it.
class PageRoleDetection {
  const PageRoleDetection({
    required this.role,
    required this.confidence,
    required this.reason,
    this.signals = const [],
  });

  final PageRole role;

  /// 0 to 1. Below 0.5 means the page was too ambiguous to decide.
  final double confidence;

  final String reason;

  final List<String> signals;

  bool get isConfident => confidence >= 0.5;
}

/// Separates series pages from chapter pages before import.
///
/// This is deliberately advisory. A confident answer stops the importer from
/// turning a title page's cover images into a fake first chapter; an ambiguous
/// answer is left for the user to resolve in the preview.
class PageRoleDetector {
  const PageRoleDetector();

  static final RegExp _chapterPath = RegExp(
    r'(?:^|/)(?:chapter|chapters|ch|read|reader|watch|episode|episodes|ep)'
    r'(?:/|[-_]|$)',
    caseSensitive: false,
  );

  static final RegExp _numericTrailingPath = RegExp(r'/\d+(?:\.\d+)?/?$');

  static final RegExp _seriesPath = RegExp(
    r'(?:^|/)(?:manga|manhwa|manhua|novel|book|books|series|title|titles|'
    r'anime|comic|comics)(?:/|[-_]|$)',
    caseSensitive: false,
  );

  static final RegExp _chapterTitle = RegExp(
    r'(?:chapter|ch\.?|episode|ep\.?|第\s*\d+\s*[話话章集]|'
    r'\d+\s*(?:話|话|章|集|화))',
    caseSensitive: false,
  );

  static final RegExp _seriesTitle = RegExp(
    r'(?:chapter\s+list|all\s+chapters|episode\s+list|table\s+of\s+contents)',
    caseSensitive: false,
  );

  static const Set<String> _chapterSchemaTypes = {
    'article',
    'blogposting',
    'chapter',
    'comicstory',
    'shortstory',
    'tvepisode',
  };

  static const Set<String> _seriesSchemaTypes = {
    'book',
    'bookseries',
    'comicseries',
    'creativeworkseries',
    'periodical',
    'tvseries',
  };

  PageRoleDetection detect(ExtractedPage page) {
    final signals = <String>[];
    final path = page.url.path.toLowerCase();
    final types = {for (final type in page.schemaTypes) type.toLowerCase()};
    final chapterLinks = page.chapters.length;
    final imageCount = page.imageUrls.length;
    final textLength = page.textContent?.trim().length ?? 0;
    final title = page.title;

    final chapterPath =
        _chapterPath.hasMatch(path) || _numericTrailingPath.hasMatch(path);
    final seriesPath = _seriesPath.hasMatch(path);

    var series = 0.0;
    var chapter = 0.0;

    if (chapterLinks >= 2) {
      series += 60;
      signals.add('$chapterLinks chapter links.');
    } else if (chapterLinks == 1) {
      series += 12;
      chapter += 8;
      signals.add('One chapter link.');
    }

    if (chapterPath) {
      chapter += 45;
      signals.add('The address looks like a chapter.');
    } else if (seriesPath) {
      series += chapterLinks == 0 ? 55 : 25;
      signals.add('The address looks like a series.');
    }

    if (_chapterTitle.hasMatch(title)) {
      chapter += 25;
      signals.add('The title names a chapter or episode.');
    } else if (_seriesTitle.hasMatch(title)) {
      series += 30;
      signals.add('The title names a chapter list.');
    }

    if (types.any(_chapterSchemaTypes.contains)) {
      chapter += 30;
      signals.add('Structured data describes a chapter.');
    }
    if (types.any(_seriesSchemaTypes.contains)) {
      series += 30;
      signals.add('Structured data describes a series.');
    }

    if (imageCount >= 3) {
      chapter += 20;
      if (imageCount >= 6) {
        chapter += 8;
      }
      signals.add('$imageCount page images.');
    }

    if (textLength >= 800) {
      chapter += 15;
      if (textLength >= 2500) {
        chapter += 10;
      }
      signals.add('$textLength characters of readable text.');
    }

    if (chapterPath && page.hasReadableContent) {
      chapter += 20;
    }

    final total = series + chapter;
    if (total == 0) {
      return const PageRoleDetection(
        role: PageRole.unknown,
        confidence: 0.2,
        reason: "This page doesn't say whether it is a series or a chapter.",
      );
    }

    final role = chapter >= series ? PageRole.chapter : PageRole.series;
    final top = chapter >= series ? chapter : series;
    final confidence = (top / total).clamp(0.0, 1.0).toDouble();

    if (top < 20 || confidence < 0.5) {
      return PageRoleDetection(
        role: PageRole.unknown,
        confidence: confidence,
        reason: 'This page is hard to classify. Choose what it is.',
        signals: List.unmodifiable(signals),
      );
    }

    return PageRoleDetection(
      role: role,
      confidence: confidence,
      reason: role == PageRole.series
          ? 'This page looks like a series or chapter list.'
          : 'This page looks like one chapter or episode.',
      signals: List.unmodifiable(signals),
    );
  }
}
