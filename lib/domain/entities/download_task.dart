import 'content_type.dart';

/// Lifecycle of one offline download.
enum DownloadStatus {
  queued('Queued'),
  downloading('Downloading'),
  paused('Paused'),
  completed('Saved offline'),
  failed('Failed');

  const DownloadStatus(this.label);

  final String label;

  bool get isActive =>
      this == DownloadStatus.queued || this == DownloadStatus.downloading;

  bool get isFinished => this == DownloadStatus.completed;
}

/// One chapter or episode being saved for offline use.
class DownloadTask {
  const DownloadTask({
    this.id,
    required this.libraryId,
    required this.chapterId,
    required this.entryTitle,
    required this.chapterTitle,
    required this.type,
    this.status = DownloadStatus.queued,
    this.progress = 0,
    this.bytesDownloaded = 0,
    this.bytesTotal,
    this.directory,
    this.error,
    this.createdAt,
    this.updatedAt,
  });

  final int? id;
  final int libraryId;
  final int chapterId;
  final String entryTitle;
  final String chapterTitle;
  final ContentType type;
  final DownloadStatus status;
  final double progress;
  final int bytesDownloaded;
  final int? bytesTotal;
  final String? directory;
  final String? error;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isActive => status.isActive;
  bool get isComplete => status.isFinished;

  DownloadTask copyWith({
    int? id,
    DownloadStatus? status,
    double? progress,
    int? bytesDownloaded,
    int? bytesTotal,
    String? directory,
    String? error,
    bool clearError = false,
    DateTime? updatedAt,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      libraryId: libraryId,
      chapterId: chapterId,
      entryTitle: entryTitle,
      chapterTitle: chapterTitle,
      type: type,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      bytesDownloaded: bytesDownloaded ?? this.bytesDownloaded,
      bytesTotal: bytesTotal ?? this.bytesTotal,
      directory: directory ?? this.directory,
      error: clearError ? null : (error ?? this.error),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// A change to an existing download row. Unset fields stay untouched.
class DownloadUpdate {
  const DownloadUpdate({
    this.status,
    this.progress,
    this.bytesDownloaded,
    this.bytesTotal,
    this.directory,
    this.error,
    this.clearError = false,
  });

  final DownloadStatus? status;
  final double? progress;
  final int? bytesDownloaded;
  final int? bytesTotal;
  final String? directory;
  final String? error;
  final bool clearError;
}

/// A download problem with a message that is safe to show.
class DownloadException implements Exception {
  const DownloadException(this.message);

  final String message;

  @override
  String toString() => message;
}
