import '../entities/chapter.dart';
import '../entities/chapter_content.dart';

/// Resolves a saved chapter into the media a downloader can save.
///
/// [ChapterContentService] implements this for real pages; tests can supply a
/// fixed loader without touching the network.
abstract interface class OfflineContentLoader {
  Future<MangaContent> loadManga(Chapter chapter);

  Future<NovelContent> loadNovel(Chapter chapter);

  Future<VideoContent> loadVideo(Chapter chapter);
}
