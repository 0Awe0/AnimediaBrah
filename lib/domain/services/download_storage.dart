import '../entities/offline_chapter.dart';

/// File-system operations the download queue needs.
abstract interface class DownloadStorage {
  /// Creates and returns the folder for one chapter.
  Future<String> chapterDirectory({
    required int libraryId,
    required int chapterId,
  });

  Future<void> writeText(String path, String contents);

  Future<void> writeManifest(String directory, OfflineChapterManifest manifest);

  Future<void> deleteDirectory(String directory);

  /// Total bytes used by a file or folder, for the storage meter.
  Future<int> sizeOf(String path);
}
