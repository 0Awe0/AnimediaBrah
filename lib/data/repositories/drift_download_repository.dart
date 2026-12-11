import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/download_task.dart';
import '../../domain/repositories/download_repository.dart';

/// Drift-backed implementation of [DownloadRepository].
class DriftDownloadRepository implements DownloadRepository {
  DriftDownloadRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<DownloadTask>> watchDownloads() {
    return _db.watchDownloads().map(
      (rows) => [for (final row in rows) _toTask(row)],
    );
  }

  @override
  Future<List<DownloadTask>> downloadsOnce() async {
    final rows = await _db.downloadsOnce();
    return [for (final row in rows) _toTask(row)];
  }

  @override
  Future<DownloadTask?> findDownload(int id) async {
    final row = await _db.downloadById(id);
    return row == null ? null : _toTask(row);
  }

  @override
  Future<DownloadTask?> findForChapter(int chapterId) async {
    final row = await _db.downloadForChapter(chapterId);
    return row == null ? null : _toTask(row);
  }

  @override
  Future<int> create(DownloadTask task) {
    final now = DateTime.now();
    return _db.insertDownload(
      DownloadsCompanion.insert(
        libraryId: task.libraryId,
        chapterId: task.chapterId,
        entryTitle: task.entryTitle,
        chapterTitle: task.chapterTitle,
        type: task.type,
        status: task.status,
        progress: Value(task.progress),
        bytesDownloaded: Value(task.bytesDownloaded),
        bytesTotal: Value(task.bytesTotal),
        directory: Value(task.directory),
        error: Value(task.error),
        createdAt: Value(task.createdAt ?? now),
        updatedAt: Value(task.updatedAt ?? now),
      ),
    );
  }

  @override
  Future<bool> claim(int id) => _db.claimDownload(id);

  @override
  Future<void> update(int id, DownloadUpdate change) {
    return _db.updateDownload(
      id,
      DownloadsCompanion(
        status: change.status == null
            ? const Value.absent()
            : Value(change.status!),
        progress: change.progress == null
            ? const Value.absent()
            : Value(change.progress!.clamp(0.0, 1.0)),
        bytesDownloaded: change.bytesDownloaded == null
            ? const Value.absent()
            : Value(change.bytesDownloaded!),
        bytesTotal: change.bytesTotal == null
            ? const Value.absent()
            : Value(change.bytesTotal),
        directory: change.directory == null
            ? const Value.absent()
            : Value(change.directory),
        error: change.clearError
            ? const Value(null)
            : (change.error == null
                  ? const Value.absent()
                  : Value(change.error)),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> delete(int id) => _db.deleteDownload(id);

  @override
  Future<DownloadTask?> nextQueued() async {
    final row = await _db.nextQueuedDownload();
    return row == null ? null : _toTask(row);
  }

  @override
  Future<void> resetInterrupted() => _db.resetInterruptedDownloads();

  DownloadTask _toTask(DownloadRow row) {
    return DownloadTask(
      id: row.id,
      libraryId: row.libraryId,
      chapterId: row.chapterId,
      entryTitle: row.entryTitle,
      chapterTitle: row.chapterTitle,
      type: row.type,
      status: row.status,
      progress: row.progress,
      bytesDownloaded: row.bytesDownloaded,
      bytesTotal: row.bytesTotal,
      directory: row.directory,
      error: row.error,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }
}
