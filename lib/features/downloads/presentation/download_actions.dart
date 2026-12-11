import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/download_task.dart';
import '../../../domain/entities/library_entry.dart';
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
