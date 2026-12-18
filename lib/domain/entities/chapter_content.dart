/// Image pages for a manga chapter, ready for the reader.
class MangaContent {
  const MangaContent({required this.pages, this.title});

  final List<Uri> pages;
  final String? title;

  int get pageCount => pages.length;
}

/// Readable text for a novel chapter.
class NovelContent {
  const NovelContent({required this.text, this.title});

  final String text;
  final String? title;
}

/// A directly playable video, plus any alternate quality URLs.
class VideoContent {
  const VideoContent({
    required this.url,
    this.title,
    this.mimeType,
    this.variants = const {},
    this.subtitleUrls = const [],
  });

  final Uri url;
  final String? title;
  final String? mimeType;

  /// Quality label to URL, for example `1080p`.
  final Map<String, Uri> variants;

  /// External subtitle files, in SRT, VTT, or ASS format.
  final List<Uri> subtitleUrls;
}

/// A user-facing chapter loading failure.
class ChapterContentException implements Exception {
  const ChapterContentException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The public HTML loaded, but playback needs the page's own player.
class WebPlaybackRequired extends ChapterContentException {
  const WebPlaybackRequired(this.url, super.message);

  final Uri url;
}
