import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/download_task.dart';
import 'package:animediabrah/features/downloads/domain/download_storage_summary.dart';

DownloadTask _task({
  required DownloadStatus status,
  required int bytes,
  ContentType type = ContentType.manga,
}) {
  return DownloadTask(
    id: bytes,
    libraryId: 1,
    chapterId: bytes,
    entryTitle: 'A title',
    chapterTitle: 'A chapter',
    type: type,
    status: status,
    bytesDownloaded: bytes,
  );
}

void main() {
  test('an empty queue has no storage numbers', () {
    final summary = DownloadStorageSummary.fromTasks(const []);

    expect(summary.isEmpty, isTrue);
    expect(summary.totalBytes, 0);
    expect(summary.completedFraction, 0);
    expect(summary.bytesByType, isEmpty);
  });

  test('groups bytes by status and content type', () {
    final summary = DownloadStorageSummary.fromTasks([
      _task(
        status: DownloadStatus.completed,
        bytes: 400,
        type: ContentType.manga,
      ),
      _task(
        status: DownloadStatus.completed,
        bytes: 600,
        type: ContentType.anime,
      ),
      _task(status: DownloadStatus.downloading, bytes: 200),
      _task(status: DownloadStatus.queued, bytes: 0),
      _task(status: DownloadStatus.paused, bytes: 100),
      _task(status: DownloadStatus.failed, bytes: 50),
    ]);

    expect(summary.totalCount, 6);
    expect(summary.totalBytes, 1350);
    expect(summary.completedCount, 2);
    expect(summary.completedBytes, 1000);
    expect(summary.activeCount, 2);
    expect(summary.activeBytes, 200);
    expect(summary.pausedBytes, 100);
    expect(summary.failedBytes, 50);
    expect(summary.bytesByType[ContentType.manga], 400);
    expect(summary.bytesByType[ContentType.anime], 600);
    expect(summary.bytesByType[ContentType.novel], isNull);
    expect(summary.completedFraction, closeTo(1000 / 1350, 0.0001));
  });

  test('negative byte counts are treated as zero', () {
    final summary = DownloadStorageSummary.fromTasks([
      _task(status: DownloadStatus.completed, bytes: -20),
    ]);

    expect(summary.totalBytes, 0);
    expect(summary.completedBytes, 0);
  });

  test('formatByteSize uses friendly units', () {
    expect(formatByteSize(0), '0 B');
    expect(formatByteSize(512), '512 B');
    expect(formatByteSize(1024), '1.0 KB');
    expect(formatByteSize(1536), '1.5 KB');
    expect(formatByteSize(1024 * 1024), '1.0 MB');
    expect(formatByteSize(1024 * 1024 * 1024 * 1024), '1.0 TB');
    expect(formatByteSize(-4), '0 B');
  });
}
