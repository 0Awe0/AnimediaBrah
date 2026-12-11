import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/storage/app_paths.dart';
import '../../domain/entities/offline_chapter.dart';
import '../../domain/services/download_storage.dart';

/// Stores downloads as ordinary files beside the database.
class FileDownloadStorage implements DownloadStorage {
  FileDownloadStorage({Directory? baseDirectory}) : _base = baseDirectory;

  final Directory? _base;
  Directory? _resolvedBase;

  Future<Directory> _baseDirectory() async {
    final cached = _resolvedBase;
    if (cached != null) {
      return cached;
    }

    final base = _base;
    final directory =
        base ?? Directory(p.join((await appDataDirectory()).path, 'downloads'));
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    _resolvedBase = directory;
    return directory;
  }

  @override
  Future<String> chapterDirectory({
    required int libraryId,
    required int chapterId,
  }) async {
    final base = await _baseDirectory();
    final directory = Directory(
      p.join(base.path, 'library_$libraryId', 'chapter_$chapterId'),
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory.path;
  }

  @override
  Future<void> writeText(String path, String contents) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    await file.writeAsString(contents, flush: true);
  }

  @override
  Future<void> writeManifest(
    String directory,
    OfflineChapterManifest manifest,
  ) {
    return writeText(
      p.join(directory, 'manifest.json'),
      const JsonEncoder.withIndent('  ').convert(manifest.toJson()),
    );
  }

  @override
  Future<void> deleteDirectory(String directory) async {
    try {
      final dir = Directory(directory);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {
      // Removing a download should never throw because a file was locked.
    }
  }

  @override
  Future<int> sizeOf(String path) async {
    try {
      final type = FileSystemEntity.typeSync(path);
      if (type == FileSystemEntityType.file) {
        return await File(path).length();
      }
      if (type != FileSystemEntityType.directory) {
        return 0;
      }

      var total = 0;
      await for (final entity in Directory(path).list(recursive: true)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}
