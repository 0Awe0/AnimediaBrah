import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/chapter.dart';
import '../entities/chapter_content.dart';
import 'offline_content_loader.dart';

/// Turns a saved chapter into reader-ready content.
///
/// Chapters store the page the user found, not the parsed media. This service
/// asks the extractor registry to read that page again when the reader opens.
class ChapterContentService implements OfflineContentLoader {
  const ChapterContentService({required this.registry});

  final ExtractorRegistry registry;

  static final RegExp _imageExtension = RegExp(
    r'\.(jpe?g|png|webp|gif|avif|bmp)$',
    caseSensitive: false,
  );

  static final RegExp _videoExtension = RegExp(
    r'\.(m3u8|mpd|mp4|m4v|webm)$',
    caseSensitive: false,
  );

  @override
  Future<MangaContent> loadManga(Chapter chapter) async {
    final uri = _requireUrl(chapter);

    if (_isImage(uri)) {
      return MangaContent(pages: [uri], title: chapter.title);
    }

    final page = await _extract(uri);
    final pages = <Uri>[for (final raw in page.imageUrls) ?_webUri(raw)];

    if (pages.isEmpty && _isImage(page.url)) {
      final fallback = _webUri(page.url.toString());
      if (fallback != null) {
        pages.add(fallback);
      }
    }

    if (pages.isEmpty) {
      throw const ChapterContentException(
        "This chapter doesn't list any pages yet. Open the chapter in the "
        'browser and add the page again.',
      );
    }

    return MangaContent(pages: pages, title: page.title);
  }

  @override
  Future<NovelContent> loadNovel(Chapter chapter) async {
    final uri = _requireUrl(chapter);
    final page = await _extract(uri);
    final text = page.textContent?.trim() ?? '';

    if (text.isEmpty) {
      throw const ChapterContentException(
        "This chapter doesn't have readable text yet. Try opening the chapter "
        'page in the browser.',
      );
    }

    return NovelContent(text: text, title: page.title);
  }

  @override
  Future<VideoContent> loadVideo(Chapter chapter) async {
    final uri = _requireUrl(chapter);

    if (_isVideo(uri)) {
      return VideoContent(
        url: uri,
        title: chapter.title,
        mimeType: _mimeFor(uri),
      );
    }

    final page = await _extract(uri);
    final video = page.video;
    if (video == null) {
      throw WebPlaybackRequired(
        uri,
        page.hasEmbeddedPlayer
            ? 'This episode uses a web player. Open the episode page to watch.'
            : "AnimediaBrah couldn't find a video it can play directly. "
                  'The episode may still play on the website.',
      );
    }
    final videoUrl = _webUri(video.url.toString());
    if (videoUrl == null) {
      throw const ChapterContentException(
        "This page's video link isn't a web address this app can play.",
      );
    }
    return VideoContent(
      url: videoUrl,
      title: page.title,
      mimeType: video.mimeType,
    );
  }

  /// Retries an extraction with a friendly message for the reader UI.
  Future<ExtractedPage> _extract(Uri uri) async {
    try {
      return await registry.extract(uri);
    } on ExtractorException catch (error) {
      throw ChapterContentException(error.message);
    } catch (_) {
      throw const ChapterContentException(
        "Couldn't open this chapter. Check your connection and try again.",
      );
    }
  }

  Uri _requireUrl(Chapter chapter) {
    final raw = chapter.url?.trim();
    final uri = raw == null ? null : Uri.tryParse(raw);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const ChapterContentException(
        'This chapter has no web address to open. Add the page again from '
        'the browser.',
      );
    }
    return uri;
  }

  Uri? _webUri(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  bool _isImage(Uri uri) => _imageExtension.hasMatch(uri.path);

  bool _isVideo(Uri uri) => _videoExtension.hasMatch(uri.path);

  String? _mimeFor(Uri uri) {
    final path = uri.path.toLowerCase();
    if (path.endsWith('.m3u8')) {
      return 'application/x-mpegURL';
    }
    if (path.endsWith('.mpd')) {
      return 'application/dash+xml';
    }
    if (path.endsWith('.webm')) {
      return 'video/webm';
    }
    if (path.endsWith('.mp4') || path.endsWith('.m4v')) {
      return 'video/mp4';
    }
    return null;
  }
}
