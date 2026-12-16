import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/entities/content_type.dart';
import '../../domain/entities/download_task.dart';
import '../../domain/entities/offline_chapter.dart';
import '../../domain/entities/offline_chapter_content.dart';
import '../../domain/repositories/download_repository.dart';
import '../../domain/services/offline_content_store.dart';

/// Reads manifests and files written by the download queue.
class FileOfflineContentStore implements OfflineContentStore {
  const FileOfflineContentStore(this._repository);

  // The queue writes flat, portable filenames. Keep separators, device paths,
  // and Windows alternate data streams out of manifest-derived file paths.
  static final _fileName = RegExp(r'^[a-zA-Z0-9_-]+\.[a-zA-Z0-9]+$');
  final DownloadRepository _repository;

  Future<bool> _hasLocalFile(String directory, String name) async {
    if (_fileName.stringMatch(name) != name) {
      return false;
    }
    return await FileSystemEntity.type(
          p.join(directory, name),
          followLinks: false,
        ) ==
        FileSystemEntityType.file;
  }

  @override
  Future<OfflineChapterContent?> forChapter(int? chapterId) async {
    if (chapterId == null) {
      return null;
    }

    try {
      final task = await _repository.findForChapter(chapterId);
      final directory = task?.directory;
      if (task == null ||
          task.status != DownloadStatus.completed ||
          directory == null) {
        return null;
      }

      if (!await _hasLocalFile(directory, 'manifest.json')) {
        return null;
      }
      final manifestFile = File(p.join(directory, 'manifest.json'));
      final decoded = jsonDecode(await manifestFile.readAsString());
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final manifest = OfflineChapterManifest.fromJson(decoded);
      if (manifest == null) {
        return null;
      }

      return switch (manifest.type) {
        ContentType.manga => await _loadManga(directory, manifest),
        ContentType.novel => await _loadNovel(directory, manifest),
        ContentType.anime => await _loadAnime(directory, manifest),
      };
    } catch (_) {
      // A corrupt or half-written download should fall back to the network.
      return null;
    }
  }

  Future<OfflineChapterContent?> _loadManga(
    String directory,
    OfflineChapterManifest manifest,
  ) async {
    if (manifest.pages.isEmpty) {
      return null;
    }
    for (final name in manifest.pages) {
      if (!await _hasLocalFile(directory, name)) {
        return null;
      }
    }
    return OfflineChapterContent(directory: directory, manifest: manifest);
  }

  Future<OfflineChapterContent?> _loadNovel(
    String directory,
    OfflineChapterManifest manifest,
  ) async {
    final textFile = manifest.textFile;
    if (textFile == null || !await _hasLocalFile(directory, textFile)) {
      return null;
    }
    final file = File(p.join(directory, textFile));
    final text = await file.readAsString();
    if (text.trim().isEmpty) {
      return null;
    }
    return OfflineChapterContent(
      directory: directory,
      manifest: manifest,
      text: text,
    );
  }

  Future<OfflineChapterContent?> _loadAnime(
    String directory,
    OfflineChapterManifest manifest,
  ) async {
    final name = manifest.videoFile ?? manifest.playlistFile;
    if (name == null || !await _hasLocalFile(directory, name)) {
      return null;
    }

    final subtitles = <String>[];
    for (final subtitle in manifest.subtitleFiles) {
      if (await _hasLocalFile(directory, subtitle)) {
        subtitles.add(subtitle);
      }
    }

    return OfflineChapterContent(
      directory: directory,
      manifest: OfflineChapterManifest(
        type: manifest.type,
        title: manifest.title,
        videoFile: manifest.videoFile == null ? null : name,
        playlistFile: manifest.videoFile == null ? name : null,
        subtitleFiles: subtitles,
        savedAt: manifest.savedAt,
      ),
    );
  }
}
