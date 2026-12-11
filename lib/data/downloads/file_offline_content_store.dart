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

  final DownloadRepository _repository;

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

      final manifestFile = File(p.join(directory, 'manifest.json'));
      if (!await manifestFile.exists()) {
        return null;
      }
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
      if (!await File(p.join(directory, name)).exists()) {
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
    if (textFile == null) {
      return null;
    }
    final file = File(p.join(directory, textFile));
    if (!await file.exists()) {
      return null;
    }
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
    if (name == null || !await File(p.join(directory, name)).exists()) {
      return null;
    }

    final subtitles = <String>[];
    for (final subtitle in manifest.subtitleFiles) {
      if (await File(p.join(directory, subtitle)).exists()) {
        subtitles.add(subtitle);
      }
    }

    return OfflineChapterContent(
      directory: directory,
      manifest: OfflineChapterManifest(
        type: manifest.type,
        title: manifest.title,
        videoFile: manifest.videoFile,
        playlistFile: manifest.playlistFile,
        subtitleFiles: subtitles,
        savedAt: manifest.savedAt,
      ),
    );
  }
}
