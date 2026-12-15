import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/download_task.dart';
import '../../../domain/entities/library_entry.dart';
import '../../../domain/services/download_manager.dart';
import 'download_providers.dart';

/// Adds a chapter to the download queue and reports the result to the user.
///
/// Every reader and the player share this so the messages stay consistent.
Future<void> enqueueChapterDownload(
  WidgetRef ref, {
  required LibraryEntry entry,
  required Chapter chapter,
  required void Function(String message) onMessage,
}) async {
  try {
    final task = await ref
        .read(downloadManagerProvider)
        .enqueue(entry: entry, chapter: chapter);
    onMessage(_messageFor(task));
  } on DownloadException catch (error) {
    onMessage(error.message);
  } catch (_) {
    onMessage("Couldn't start this download. Try again in a moment.");
  }
}

String _messageFor(DownloadTask task) {
  return switch (task.status) {
    DownloadStatus.completed => 'This chapter is already saved offline.',
    DownloadStatus.failed => 'Download restarted.',
    DownloadStatus.paused => 'Download resumed.',
    DownloadStatus.queued || DownloadStatus.downloading =>
      'Saving "${task.chapterTitle}" for offline use.',
  };
}

/// Pauses an active download or resumes a paused one.
Future<String?> toggleDownloadPause(
  DownloadManager manager,
  DownloadTask task,
) async {
  final id = task.id;
  if (id == null) {
    return null;
  }

  try {
    if (task.status == DownloadStatus.paused) {
      await manager.resume(id);
      return 'Download resumed.';
    }
    await manager.pause(id);
    return 'Download paused.';
  } catch (_) {
    return "Couldn't update this download. Try again in a moment.";
  }
}

/// Pauses every active and queued download.
Future<String?> pauseAllDownloads(DownloadManager manager) async {
  try {
    final count = await manager.pauseAll();
    if (count == 0) {
      return 'No active downloads to pause.';
    }
    return 'Paused $count ${count == 1 ? 'download' : 'downloads'}.';
  } catch (_) {
    return "Couldn't pause the downloads. Try again in a moment.";
  }
}

/// Requeues every paused download.
Future<String?> resumePausedDownloads(DownloadManager manager) async {
  try {
    final count = await manager.resumePaused();
    if (count == 0) {
      return 'No paused downloads to resume.';
    }
    return 'Resumed $count ${count == 1 ? 'download' : 'downloads'}.';
  } catch (_) {
    return "Couldn't resume the paused downloads. Try again in a moment.";
  }
}

/// Requeues a failed download.
Future<String?> retryDownload(
  DownloadManager manager,
  DownloadTask task,
) async {
  final id = task.id;
  if (id == null) {
    return null;
  }

  try {
    await manager.retry(id);
    return 'Download restarted.';
  } catch (_) {
    return "Couldn't restart this download.";
  }
}

/// Deletes one saved file and its queue row.
Future<String?> removeDownload(
  DownloadManager manager,
  DownloadTask task,
) async {
  final id = task.id;
  if (id == null) {
    return null;
  }

  try {
    await manager.remove(id);
    return 'Removed "${task.chapterTitle}".';
  } catch (_) {
    return "Couldn't remove this download.";
  }
}

/// Removes every task in [tasks], reporting how many were cleared.
Future<int> removeDownloads(
  DownloadManager manager,
  Iterable<DownloadTask> tasks,
) async {
  var removed = 0;
  for (final task in tasks) {
    final id = task.id;
    if (id == null) {
      continue;
    }
    try {
      await manager.remove(id);
      removed++;
    } catch (_) {
      // Keep clearing the rest; one stuck file should not block the cleanup.
    }
  }
  return removed;
}
