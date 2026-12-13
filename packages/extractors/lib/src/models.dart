/// Models shared by extractors and the app.
enum ExtractedKind { manga, novel, anime }

/// A chapter or episode link discovered on a page.
class ExtractedChapter {
  const ExtractedChapter({
    required this.title,
    required this.url,
    this.number,
    this.durationSeconds,
    this.thumbnailUrl,
  });

  final String title;
  final Uri url;
  final String? number;
  final int? durationSeconds;
  final Uri? thumbnailUrl;
}

/// A directly playable video found on a page.
class ExtractedVideo {
  const ExtractedVideo({required this.url, this.mimeType});

  final Uri url;
  final String? mimeType;

  bool get isHls =>
      mimeType == 'application/x-mpegurl' ||
      url.path.toLowerCase().endsWith('.m3u8');

  bool get isDash =>
      mimeType == 'application/dash+xml' ||
      url.path.toLowerCase().endsWith('.mpd');

  bool get isProgressive =>
      !isHls &&
      !isDash &&
      (mimeType?.startsWith('video/') ??
          false ||
              url.path.toLowerCase().endsWith('.mp4') ||
              url.path.toLowerCase().endsWith('.webm') ||
              url.path.toLowerCase().endsWith('.m4v'));
}

/// Everything an extractor could learn from a page.
///
/// Extractors fill what they can. The app's content-type detector combines
/// [chapters], [imageUrls], [video], and [textContent] into a reader choice.
class ExtractedPage {
  const ExtractedPage({
    required this.url,
    required this.title,
    required this.extractorId,
    this.coverUrl,
    this.description,
    this.author,
    this.siteName,
    this.chapters = const [],
    this.imageUrls = const [],
    this.video,
    this.textContent,
    this.kindHint,
    this.schemaTypes = const [],
    this.embedUrls = const [],
  });

  final Uri url;
  final String title;
  final String extractorId;
  final Uri? coverUrl;
  final String? description;
  final String? author;
  final String? siteName;
  final List<ExtractedChapter> chapters;
  final List<String> imageUrls;
  final ExtractedVideo? video;
  final String? textContent;

  /// JSON-LD `@type` values found on the page, such as `VideoObject` or
  /// `ComicStory`. Helps content-type detection without trusting one signal.
  final List<String> schemaTypes;

  /// Embedded player URLs (`<iframe>`), which cannot be played directly but
  /// tell the app the page is an episode and should be opened in a browser.
  final List<Uri> embedUrls;

  /// Set by site-specific extractors that already know the content type.
  final ExtractedKind? kindHint;

  /// True when the page itself has enough content to open as one chapter.
  bool get hasReadableContent =>
      video != null ||
      imageUrls.isNotEmpty ||
      (textContent?.trim().length ?? 0) >= 80;

  /// True when the page can become a chapter, even if only as an embedded
  /// player that opens in the browser.
  bool get hasEmbeddedPlayer => embedUrls.isNotEmpty;

  bool get hasImportableContent => hasReadableContent || hasEmbeddedPlayer;

  /// A synthetic chapter for pages that are themselves the chapter.
  ExtractedChapter get singleChapter =>
      ExtractedChapter(title: title, url: url);
}
