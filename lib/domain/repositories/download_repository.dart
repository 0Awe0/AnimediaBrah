import '../entities/download_task.dart';

/// Persistence contract for the download queue.
abstract interface class DownloadRepository {
  Stream<List<DownloadTask>> watchDownloads();

  Future<List<DownloadTask>> downloadsOnce();

  Future<DownloadTask?> findDownload(int id);

  Future<DownloadTask?> findForChapter(int chapterId);

  Future<int> create(DownloadTask task);

  /// Atomically moves a queued task to downloading. False means another worker
  /// claimed it first.
  Future<bool> claim(int id);

  Future<void> update(int id, DownloadUpdate change);

  Future<void> delete(int id);

  /// The oldest task still waiting in the queue.
  Future<DownloadTask?> nextQueued();

  /// Moves downloads interrupted by a crash back into the queue.
  Future<void> resetInterrupted();
}
