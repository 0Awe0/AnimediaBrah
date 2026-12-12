import '../../../domain/entities/content_type.dart';
import '../../../domain/entities/download_task.dart';

/// Storage numbers for the downloads screen and its storage manager.
///
/// Bytes come from the queue rows: completed tasks hold the final saved size
/// and active tasks hold however much has been written so far.
class DownloadStorageSummary {
  const DownloadStorageSummary({
    required this.totalBytes,
    required this.completedBytes,
    required this.activeBytes,
    required this.pausedBytes,
    required this.failedBytes,
    required this.totalCount,
    required this.completedCount,
    required this.activeCount,
    required this.pausedCount,
    required this.failedCount,
    required this.bytesByType,
  });

  factory DownloadStorageSummary.fromTasks(Iterable<DownloadTask> tasks) {
    var totalBytes = 0;
    var completedBytes = 0;
    var activeBytes = 0;
    var pausedBytes = 0;
    var failedBytes = 0;
    var totalCount = 0;
    var completedCount = 0;
    var activeCount = 0;
    var pausedCount = 0;
    var failedCount = 0;
    final bytesByType = <ContentType, int>{};

    for (final task in tasks) {
      final bytes = task.bytesDownloaded < 0 ? 0 : task.bytesDownloaded;
      totalBytes += bytes;
      totalCount++;

      switch (task.status) {
        case DownloadStatus.queued || DownloadStatus.downloading:
          activeBytes += bytes;
          activeCount++;
        case DownloadStatus.paused:
          pausedBytes += bytes;
          pausedCount++;
        case DownloadStatus.failed:
          failedBytes += bytes;
          failedCount++;
        case DownloadStatus.completed:
          completedBytes += bytes;
          completedCount++;
          bytesByType.update(
            task.type,
            (value) => value + bytes,
            ifAbsent: () => bytes,
          );
      }
    }

    return DownloadStorageSummary(
      totalBytes: totalBytes,
      completedBytes: completedBytes,
      activeBytes: activeBytes,
      pausedBytes: pausedBytes,
      failedBytes: failedBytes,
      totalCount: totalCount,
      completedCount: completedCount,
      activeCount: activeCount,
      pausedCount: pausedCount,
      failedCount: failedCount,
      bytesByType: Map.unmodifiable(bytesByType),
    );
  }

  final int totalBytes;
  final int completedBytes;
  final int activeBytes;
  final int pausedBytes;
  final int failedBytes;
  final int totalCount;
  final int completedCount;
  final int activeCount;
  final int pausedCount;
  final int failedCount;
  final Map<ContentType, int> bytesByType;

  bool get isEmpty => totalCount == 0;

  bool get hasCompleted => completedCount > 0;

  /// How much of the used space belongs to finished downloads, from 0 to 1.
  double get completedFraction =>
      totalBytes == 0 ? 0 : completedBytes / totalBytes;
}

/// Friendly file size for headers and storage rows.
String formatByteSize(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes < 0 ? 0.0 : bytes.toDouble();
  var unit = 0;

  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }

  if (unit == 0) {
    return '${value.round()} B';
  }
  final fixed = value >= 100 ? 0 : 1;
  return '${value.toStringAsFixed(fixed)} ${units[unit]}';
}
