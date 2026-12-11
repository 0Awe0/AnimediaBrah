import '../entities/offline_chapter_content.dart';

/// Finds verified files for chapters the user saved offline.
abstract interface class OfflineContentStore {
  /// Returns null when the chapter has no complete saved copy on disk.
  Future<OfflineChapterContent?> forChapter(int? chapterId);
}
