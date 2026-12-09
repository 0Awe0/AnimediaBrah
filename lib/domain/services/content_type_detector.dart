import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/content_type.dart';

/// The reader/player the app should open for an imported page.
class ContentDetection {
  const ContentDetection({
    required this.type,
    required this.confidence,
    required this.reason,
    this.signals = const [],
  });

  final ContentType type;

  /// 0 to 1. Below 0.5 means the page was ambiguous.
  final double confidence;

  final String reason;

  /// Human-readable clues, useful in logs and debug screens.
  final List<String> signals;

  bool get isConfident => confidence >= 0.5;
}

/// Chooses manga, novel, or anime from extractor signals.
///
/// Site-specific hints win. Otherwise video, image density, text length, and
/// chapter/episode labels vote, so a single odd signal cannot flip the result.
class ContentTypeDetector {
  const ContentTypeDetector();

  static final RegExp _episodeLabel = RegExp(
    r'\b(episode|ep\.?|anime)\b',
    caseSensitive: false,
  );

  static final RegExp _chapterLabel = RegExp(
    r'\b(chapter|ch\.?|volume|vol\.?)\b',
    caseSensitive: false,
  );

  ContentDetection detect(ExtractedPage page) {
    final signals = <String>[];

    if (page.kindHint != null) {
      final type = _fromHint(page.kindHint!);
      signals.add('The source declared ${type.label.toLowerCase()} content.');
      return ContentDetection(
        type: type,
        confidence: 0.98,
        reason: 'The source told us what this is.',
        signals: signals,
      );
    }

    final imageCount = page.imageUrls.length;
    final textLength = page.textContent?.trim().length ?? 0;
    final episodeLinks = page.chapters
        .where((chapter) => _episodeLabel.hasMatch(chapter.title))
        .length;
    final chapterLinks = page.chapters
        .where((chapter) => _chapterLabel.hasMatch(chapter.title))
        .length;

    var anime = 0.0;
    var manga = 0.0;
    var novel = 0.0;

    if (page.video != null) {
      anime += 70;
      signals.add('The page contains a playable video.');
      if (page.video!.isHls || page.video!.isDash) {
        anime += 15;
        signals.add(
          page.video!.isHls ? 'The stream is HLS.' : 'The stream is DASH.',
        );
      }
    }

    for (final schemaType in page.schemaTypes) {
      final type = schemaType.toLowerCase();
      if (type.contains('video') ||
          type.contains('movie') ||
          type.contains('tv') ||
          type.contains('episode')) {
        anime += 30;
        signals.add('Structured data calls this a $schemaType.');
      } else if (type.contains('comic') ||
          type.contains('manga') ||
          type.contains('manhwa') ||
          type.contains('manhua')) {
        manga += 30;
        signals.add('Structured data calls this a $schemaType.');
      } else if (type.contains('book') ||
          type.contains('novel') ||
          type.contains('article') ||
          type.contains('story')) {
        novel += 25;
        signals.add('Structured data calls this a $schemaType.');
      }
    }

    if (episodeLinks > 0) {
      anime += 18 + (episodeLinks.clamp(0, 10) * 3.0);
      signals.add('$episodeLinks episode link${episodeLinks == 1 ? '' : 's'}.');
    }

    if (imageCount > 0) {
      manga += imageCount.clamp(0, 8) * 6.0;
      if (imageCount >= 3) {
        manga += 8;
      }
      if (imageCount >= 6) {
        manga += 8;
      }
      signals.add('$imageCount page image${imageCount == 1 ? '' : 's'}.');
    }

    if (textLength > 0) {
      novel += (textLength / 50).clamp(0, 50);
      if (textLength >= 1200) {
        novel += 10;
      }
      if (textLength >= 2500) {
        novel += 10;
      }
      if (textLength >= 400) {
        signals.add('About $textLength characters of readable text.');
      }
    }

    if (chapterLinks > 0) {
      if (imageCount >= 2) {
        manga += 10;
      } else if (textLength >= 500 || textLength == 0) {
        novel += 10;
      }
      signals.add('$chapterLinks chapter link${chapterLinks == 1 ? '' : 's'}.');
    }

    final scores = <ContentType, double>{
      ContentType.anime: anime,
      ContentType.manga: manga,
      ContentType.novel: novel,
    };
    final total = anime + manga + novel;

    if (total == 0) {
      return ContentDetection(
        type: ContentType.novel,
        confidence: 0.1,
        reason: 'Not enough clues yet. The text reader is the safe default.',
        signals: const ['No video, images, text, or chapter labels found.'],
      );
    }

    var winner = ContentType.novel;
    var topScore = 0.0;
    for (final entry in scores.entries) {
      if (entry.value > topScore) {
        winner = entry.key;
        topScore = entry.value;
      }
    }

    final confidence = (topScore / total).clamp(0.0, 1.0).toDouble();
    final reason = switch (winner) {
      ContentType.anime => 'This page looks like an anime stream.',
      ContentType.manga => 'This page looks like a manga chapter list.',
      ContentType.novel => 'This page looks like a text story.',
    };

    return ContentDetection(
      type: winner,
      confidence: confidence,
      reason: reason,
      signals: List.unmodifiable(signals),
    );
  }

  ContentType _fromHint(ExtractedKind hint) {
    return switch (hint) {
      ExtractedKind.anime => ContentType.anime,
      ExtractedKind.manga => ContentType.manga,
      ExtractedKind.novel => ContentType.novel,
    };
  }
}
