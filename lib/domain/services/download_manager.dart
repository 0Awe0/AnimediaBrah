// The constructor takes readable public names and stores private fields, so the
// initializing-formal suggestion does not apply here.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../entities/chapter.dart';
import '../entities/chapter_content.dart';
import '../entities/content_type.dart';
import '../entities/download_preferences.dart';
import '../entities/download_task.dart';
import '../entities/library_entry.dart';
import '../entities/offline_chapter.dart';
import '../repositories/download_repository.dart';
import '../repositories/library_repository.dart';
import 'download_client.dart';
import 'download_preferences_store.dart';
import 'download_scheduler.dart';
import 'download_storage.dart';
import 'hls_playlist.dart';
import 'network_status_service.dart';
import 'offline_content_loader.dart';

/// Saves chapters and episodes for offline use.
///
/// The queue is persisted in the database, so it survives restarts. Only one
/// task is claimed at a time, which keeps a foreground worker and an Android
/// background worker from downloading the same chapter twice.
class DownloadManager {
  DownloadManager({
    required DownloadRepository repository,
    required LibraryRepository library,
    required OfflineContentLoader content,
    required DownloadClient client,
    required DownloadStorage storage,
    required DownloadPreferencesStore preferences,
    required NetworkStatusService network,
    DownloadScheduler scheduler = const NoopDownloadScheduler(),
    this.recoverInterruptedOnStart = true,
  }) : _repository = repository,
       _library = library,
       _content = content,
       _client = client,
       _storage = storage,
       _preferences = preferences,
       _network = network,
       _scheduler = scheduler;

  final DownloadRepository _repository;
  final LibraryRepository _library;
  final OfflineContentLoader _content;
  final DownloadClient _client;
  final DownloadStorage _storage;
  final DownloadPreferencesStore _preferences;
  final NetworkStatusService _network;
  final DownloadScheduler _scheduler;

  /// A fresh app session can safely requeue tasks left mid-transfer by a crash.
  final bool recoverInterruptedOnStart;

  final Map<int, DownloadCancelToken> _cancellations = {};
  final Map<int, ({DateTime at, double progress})> _lastWrites = {};

  Future<void>? _running;
  bool _disposed = false;
  bool _recovered = false;
  bool _queuePaused = false;

  Stream<List<DownloadTask>> watchDownloads() => _repository.watchDownloads();

  Future<List<DownloadTask>> downloadsOnce() => _repository.downloadsOnce();

  Future<DownloadTask?> findForChapter(int chapterId) =>
      _repository.findForChapter(chapterId);

  /// Adds a chapter to the queue, or requeues a paused/failed one.
  Future<DownloadTask> enqueue({
    required LibraryEntry entry,
    required Chapter chapter,
  }) async {
    final libraryId = entry.id ?? chapter.libraryId;
    final chapterId = chapter.id;
    if (chapterId == null) {
      throw const DownloadException(
        "This chapter isn't saved yet, so it can't be downloaded.",
      );
    }

    final existing = await _repository.findForChapter(chapterId);
    if (existing?.status == DownloadStatus.completed) {
      return existing!;
    }
    if (existing?.status == DownloadStatus.downloading) {
      return existing!;
    }
    _queuePaused = false;
    if (existing?.status == DownloadStatus.queued) {
      unawaited(processQueue());
      unawaited(_scheduler.requestRun());
      return existing!;
    }

    late final DownloadTask task;
    if (existing != null) {
      await _repository.update(
        existing.id!,
        const DownloadUpdate(status: DownloadStatus.queued, clearError: true),
      );
      task = existing.copyWith(
        status: DownloadStatus.queued,
        clearError: true,
        updatedAt: DateTime.now(),
      );
    } else {
      final draft = DownloadTask(
        libraryId: libraryId,
        chapterId: chapterId,
        entryTitle: entry.title,
        chapterTitle: chapter.title,
        type: entry.type,
      );
      final id = await _repository.create(draft);
      task = draft.copyWith(id: id, updatedAt: DateTime.now());
    }

    unawaited(processQueue());
    unawaited(_scheduler.requestRun());
    return task;
  }

  /// Runs queued downloads until the queue is empty or Wi-Fi is required.
  Future<void> processQueue() {
    final running = _running;
    if (running != null) {
      return running;
    }

    // A queue-level failure (for example a locked database) must not crash the
    // app or the background worker; task failures are recorded per download.
    final future = _drainQueue().catchError((Object _) {});
    _running = future;
    return future.whenComplete(() {
      if (identical(_running, future)) {
        _running = null;
      }
    });
  }

  Future<void> _drainQueue() async {
    if (_disposed) {
      return;
    }

    if (recoverInterruptedOnStart && !_recovered) {
      _recovered = true;
      await _repository.resetInterrupted();
    }

    final preferences = await _preferences.load();
    if (preferences.wifiOnly && !await _network.isOnUnmeteredNetwork()) {
      return;
    }

    while (!_disposed && !_queuePaused) {
      final next = await _repository.nextQueued();
      final id = next?.id;
      if (next == null || id == null) {
        break;
      }
      if (_queuePaused) {
        break;
      }

      final claimed = await _repository.claim(id);
      if (!claimed) {
        continue;
      }
      if (_queuePaused) {
        await _markPaused(id);
        break;
      }

      await _runTask(next);
    }
  }

  Future<void> pause(int id) async {
    _cancellations[id]?.cancel();
    await _repository.update(
      id,
      const DownloadUpdate(status: DownloadStatus.paused),
    );
  }

  /// Pauses every queued and active download and stops claiming new work.
  Future<int> pauseAll() async {
    _queuePaused = true;
    final tasks = await _repository.downloadsOnce();
    var paused = 0;
    for (final task in tasks) {
      final id = task.id;
      if (id == null) {
        continue;
      }
      if (task.status != DownloadStatus.queued &&
          task.status != DownloadStatus.downloading) {
        continue;
      }
      _cancellations[id]?.cancel();
      await _repository.update(
        id,
        const DownloadUpdate(status: DownloadStatus.paused, clearError: true),
      );
      paused++;
    }
    return paused;
  }

  /// Requeues every paused download and starts the queue again.
  Future<int> resumePaused() async {
    final tasks = await _repository.downloadsOnce();
    var resumed = 0;
    for (final task in tasks) {
      final id = task.id;
      if (id == null || task.status != DownloadStatus.paused) {
        continue;
      }
      await _repository.update(
        id,
        const DownloadUpdate(status: DownloadStatus.queued, clearError: true),
      );
      resumed++;
    }
    if (resumed > 0) {
      _queuePaused = false;
      unawaited(processQueue());
      unawaited(_scheduler.requestRun());
    }
    return resumed;
  }

  Future<void> resume(int id) async {
    _queuePaused = false;
    await _repository.update(
      id,
      const DownloadUpdate(status: DownloadStatus.queued, clearError: true),
    );
    unawaited(processQueue());
    unawaited(_scheduler.requestRun());
  }

  Future<void> retry(int id) => resume(id);

  Future<void> remove(int id) async {
    final task = await _repository.findDownload(id);
    _cancellations[id]?.cancel();

    final directory = task?.directory;
    if (directory != null) {
      await _storage.deleteDirectory(directory);
    }
    await _repository.delete(id);

    if (task != null) {
      await _library.setChapterDownloaded(task.chapterId, false);
    }
  }

  /// Deletes the saved copy once a chapter is finished, when enabled.
  Future<void> autoDeleteIfFinished(int? chapterId) async {
    if (_disposed || chapterId == null) {
      return;
    }
    try {
      final preferences = await _preferences.load();
      if (!preferences.autoDeleteFinished) {
        return;
      }
      final task = await _repository.findForChapter(chapterId);
      final id = task?.id;
      if (id == null || task?.status != DownloadStatus.completed) {
        return;
      }
      await remove(id);
    } catch (_) {
      // Auto-delete is a convenience, never a reason to interrupt reading.
    }
  }

  void dispose() {
    _disposed = true;
    for (final token in _cancellations.values) {
      token.cancel();
    }
    _cancellations.clear();
  }

  Future<void> _runTask(DownloadTask task) async {
    final id = task.id!;
    final token = DownloadCancelToken();
    _cancellations[id] = token;
    _lastWrites.remove(id);

    try {
      final chapter = await _library.findChapter(task.chapterId);
      final entry = await _library.findEntry(task.libraryId);
      if (chapter == null || entry == null) {
        throw const DownloadException(
          'This title is no longer in your library.',
        );
      }

      final directory = await _storage.chapterDirectory(
        libraryId: task.libraryId,
        chapterId: task.chapterId,
      );
      await _repository.update(id, DownloadUpdate(directory: directory));

      final saved = switch (entry.type) {
        ContentType.manga => await _saveManga(id, chapter, directory, token),
        ContentType.novel => await _saveNovel(id, chapter, directory),
        ContentType.anime => await _saveAnime(id, chapter, directory, token),
      };

      token.throwIfCancelled();
      await _storage.writeManifest(directory, saved.manifest);
      await _repository.update(
        id,
        DownloadUpdate(
          status: DownloadStatus.completed,
          progress: 1,
          bytesDownloaded: saved.bytes,
          bytesTotal: saved.bytes,
          clearError: true,
        ),
      );

      await _library.setChapterDownloaded(task.chapterId, true);
    } on DownloadCancelledException {
      await _markPaused(id);
    } catch (error) {
      if (token.isCancelled) {
        await _markPaused(id);
      } else {
        await _repository.update(
          id,
          DownloadUpdate(
            status: DownloadStatus.failed,
            error: _messageFor(error),
          ),
        );
        await _library.setChapterDownloaded(task.chapterId, false);
      }
    } finally {
      _cancellations.remove(id);
      _lastWrites.remove(id);
    }
  }

  Future<void> _markPaused(int id) {
    return _repository.update(
      id,
      const DownloadUpdate(status: DownloadStatus.paused, clearError: true),
    );
  }

  Future<_SavedContent> _saveManga(
    int id,
    Chapter chapter,
    String directory,
    DownloadCancelToken token,
  ) async {
    final content = await _content.loadManga(chapter);
    if (content.pages.isEmpty) {
      throw const DownloadException('This chapter has no pages to save.');
    }

    final names = <String>[];
    var bytes = 0;

    for (var index = 0; index < content.pages.length; index++) {
      token.throwIfCancelled();
      final page = content.pages[index];
      final name =
          'page_${(index + 1).toString().padLeft(4, '0')}'
          '${_extensionFor(page, fallback: '.jpg')}';
      var receivedBefore = 0;

      await _client.download(
        page,
        p.join(directory, name),
        cancelToken: token,
        onProgress: (received, total) {
          final delta = received - receivedBefore;
          if (delta > 0) {
            bytes += delta;
            receivedBefore = received;
          }
          final fileFraction = total != null && total > 0
              ? (received / total).clamp(0.0, 1.0)
              : 0.5;
          unawaited(
            _report(
              id,
              progress: (index + fileFraction) / content.pages.length,
              bytesDownloaded: bytes,
            ),
          );
        },
      );
      names.add(name);
      unawaited(
        _report(
          id,
          progress: (index + 1) / content.pages.length,
          bytesDownloaded: bytes,
        ),
      );
    }

    return _SavedContent(
      manifest: OfflineChapterManifest(
        type: ContentType.manga,
        title: content.title ?? chapter.title,
        pages: names,
        savedAt: DateTime.now(),
      ),
      bytes: bytes,
    );
  }

  Future<_SavedContent> _saveNovel(
    int id,
    Chapter chapter,
    String directory,
  ) async {
    final content = await _content.loadNovel(chapter);
    final text = content.text.trim();
    if (text.isEmpty) {
      throw const DownloadException('This chapter has no text to save.');
    }

    const fileName = 'chapter.txt';
    await _storage.writeText(p.join(directory, fileName), text);
    await _report(id, progress: 0.5, bytesDownloaded: text.length, force: true);

    return _SavedContent(
      manifest: OfflineChapterManifest(
        type: ContentType.novel,
        title: content.title ?? chapter.title,
        textFile: fileName,
        savedAt: DateTime.now(),
      ),
      bytes: text.length,
    );
  }

  Future<_SavedContent> _saveAnime(
    int id,
    Chapter chapter,
    String directory,
    DownloadCancelToken token,
  ) async {
    final content = await _content.loadVideo(chapter);
    var bytes = 0;
    String? videoFile;
    String? playlistFile;

    if (_isHls(content)) {
      playlistFile = 'video.m3u8';
      bytes = await _saveHls(id, content.url, directory, token);
    } else {
      videoFile = 'video${_extensionFor(content.url, fallback: '.mp4')}';
      await _client.download(
        content.url,
        p.join(directory, videoFile),
        cancelToken: token,
        onProgress: (received, total) {
          bytes = received;
          unawaited(
            _report(
              id,
              progress: total != null && total > 0 ? received / total : 0.1,
              bytesDownloaded: received,
              bytesTotal: total,
            ),
          );
        },
      );
    }

    final subtitles = await _saveSubtitles(
      id,
      content.subtitleUrls,
      directory,
      token,
    );

    return _SavedContent(
      manifest: OfflineChapterManifest(
        type: ContentType.anime,
        title: content.title ?? chapter.title,
        videoFile: videoFile,
        playlistFile: playlistFile,
        subtitleFiles: subtitles,
        savedAt: DateTime.now(),
      ),
      bytes: bytes,
    );
  }

  Future<int> _saveHls(
    int id,
    Uri url,
    String directory,
    DownloadCancelToken token,
  ) async {
    var playlist = parseHlsPlaylist(
      await _client.fetchText(url, cancelToken: token),
      url,
    );

    if (playlist.isMaster) {
      final best = playlist.bestVariant;
      if (best == null) {
        throw const DownloadException('This stream has no playable quality.');
      }
      playlist = parseHlsPlaylist(
        await _client.fetchText(best.uri, cancelToken: token),
        best.uri,
      );
    }

    if (playlist.encrypted) {
      throw const DownloadException(
        'This stream is encrypted, so it cannot be saved for offline use.',
      );
    }
    if (playlist.segments.isEmpty) {
      throw const DownloadException(
        'This stream did not list any video segments to save.',
      );
    }

    final initNames = <String>[];
    for (var index = 0; index < playlist.initSegments.length; index++) {
      token.throwIfCancelled();
      final init = playlist.initSegments[index];
      final name =
          'init_${index.toString().padLeft(3, '0')}'
          '${_extensionFor(init, fallback: '.mp4')}';
      await _client.download(init, p.join(directory, name), cancelToken: token);
      initNames.add(name);
    }

    final segmentNames = <String>[];
    final total = playlist.initSegments.length + playlist.segments.length;
    var completed = playlist.initSegments.length;
    var bytes = 0;

    for (var index = 0; index < playlist.segments.length; index++) {
      token.throwIfCancelled();
      final segment = playlist.segments[index];
      final name =
          'segment_${index.toString().padLeft(5, '0')}'
          '${_extensionFor(segment.uri, fallback: '.ts')}';
      var receivedBefore = 0;

      await _client.download(
        segment.uri,
        p.join(directory, name),
        cancelToken: token,
        onProgress: (received, _) {
          final delta = received - receivedBefore;
          if (delta > 0) {
            bytes += delta;
            receivedBefore = received;
          }
          unawaited(
            _report(id, progress: completed / total, bytesDownloaded: bytes),
          );
        },
      );
      segmentNames.add(name);
      completed++;
      unawaited(
        _report(id, progress: completed / total, bytesDownloaded: bytes),
      );
    }

    final target = playlist.segments
        .map((segment) => segment.duration.ceil())
        .fold<int>(10, math.max);
    final buffer = StringBuffer()
      ..writeln('#EXTM3U')
      ..writeln('#EXT-X-VERSION:3')
      ..writeln('#EXT-X-PLAYLIST-TYPE:VOD')
      ..writeln('#EXT-X-TARGETDURATION:$target')
      ..writeln('#EXT-X-MEDIA-SEQUENCE:0');

    for (final name in initNames) {
      buffer.writeln('#EXT-X-MAP:URI="$name"');
    }
    for (var index = 0; index < segmentNames.length; index++) {
      buffer.writeln(
        '#EXTINF:${playlist.segments[index].duration.toStringAsFixed(3)},',
      );
      buffer.writeln(segmentNames[index]);
    }
    buffer.writeln('#EXT-X-ENDLIST');

    await _storage.writeText(
      p.join(directory, 'video.m3u8'),
      buffer.toString(),
    );
    return bytes;
  }

  Future<List<String>> _saveSubtitles(
    int id,
    List<Uri> urls,
    String directory,
    DownloadCancelToken token,
  ) async {
    final names = <String>[];
    for (var index = 0; index < urls.length; index++) {
      token.throwIfCancelled();
      final name =
          'subtitle_${(index + 1).toString().padLeft(3, '0')}'
          '${_extensionFor(urls[index], fallback: '.vtt')}';
      try {
        await _client.download(
          urls[index],
          p.join(directory, name),
          cancelToken: token,
        );
        names.add(name);
      } on DownloadCancelledException {
        rethrow;
      } catch (_) {
        // A missing subtitle should not discard the video download.
      }
    }
    return names;
  }

  Future<void> _report(
    int id, {
    required double progress,
    int? bytesDownloaded,
    int? bytesTotal,
    bool force = false,
  }) async {
    final now = DateTime.now();
    final last = _lastWrites[id];
    final clamped = progress.clamp(0.0, 1.0);

    if (!force &&
        last != null &&
        now.difference(last.at) < const Duration(milliseconds: 250) &&
        (clamped - last.progress).abs() < 0.01) {
      return;
    }

    _lastWrites[id] = (at: now, progress: clamped);
    await _repository.update(
      id,
      DownloadUpdate(
        progress: clamped,
        bytesDownloaded: bytesDownloaded,
        bytesTotal: bytesTotal,
      ),
    );
  }

  bool _isHls(VideoContent content) {
    final mime = (content.mimeType ?? '').toLowerCase();
    return mime.contains('mpegurl') ||
        content.url.path.toLowerCase().endsWith('.m3u8');
  }

  String _extensionFor(Uri uri, {required String fallback}) {
    if (uri.pathSegments.isEmpty) {
      return fallback;
    }
    final name = uri.pathSegments.last;
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) {
      return fallback;
    }
    final extension = name.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{1,7}$').hasMatch(extension)
        ? extension
        : fallback;
  }

  String _messageFor(Object error) {
    if (error is DownloadException) {
      return error.message;
    }
    if (error is DownloadClientException) {
      return error.message;
    }
    if (error is ChapterContentException) {
      return error.message;
    }
    return "Couldn't save this chapter. Check your connection and try again.";
  }
}

class _SavedContent {
  const _SavedContent({required this.manifest, required this.bytes});

  final OfflineChapterManifest manifest;
  final int bytes;
}

/// Kept here so both the queue and settings can share one default.
const DownloadPreferences defaultDownloadPreferences = DownloadPreferences();
