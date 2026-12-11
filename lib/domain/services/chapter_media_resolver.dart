import '../entities/chapter.dart';
import '../entities/chapter_content.dart';
import '../entities/offline_chapter_content.dart';
import 'chapter_content_service.dart';

/// Looks up a verified saved copy. Only called for chapters marked downloaded.
typedef OfflineChapterLoader = Future<OfflineChapterContent?> Function(
  int? chapterId,
);

/// Resolves chapter media, preferring a verified offline copy.
///
/// When a saved copy is incomplete or corrupt the resolver quietly falls back
/// to the online extractor, so a half-deleted download never dead-ends a
/// reader.
class ChapterMediaResolver {
  const ChapterMediaResolver({required this.online, required this.offline});

  final ChapterContentService online;
  final OfflineChapterLoader offline;

  Future<MangaContent> loadManga(Chapter chapter) async {
    final saved = await _saved(chapter);
    if (saved != null && saved.pageUris.isNotEmpty) {
      return MangaContent(pages: saved.pageUris, title: saved.manifest.title);
    }
    return online.loadManga(chapter);
  }

  Future<NovelContent> loadNovel(Chapter chapter) async {
    final saved = await _saved(chapter);
    final text = saved?.text?.trim() ?? '';
    if (text.isNotEmpty) {
      return NovelContent(text: text, title: saved!.manifest.title);
    }
    return online.loadNovel(chapter);
  }

  Future<VideoContent> loadVideo(Chapter chapter) async {
    final saved = await _saved(chapter);
    final url = saved?.videoUri;
    if (saved != null && url != null) {
      return VideoContent(
        url: url,
        title: saved.manifest.title,
        mimeType: saved.videoMimeType,
        subtitleUrls: saved.subtitleUris,
      );
    }
    return online.loadVideo(chapter);
  }

  Future<OfflineChapterContent?> _saved(Chapter chapter) async {
    if (!chapter.isDownloaded) {
      return null;
    }
    return offline(chapter.id);
  }
}
