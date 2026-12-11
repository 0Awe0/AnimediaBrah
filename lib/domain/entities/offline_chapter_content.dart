import 'package:path/path.dart' as p;

import 'offline_chapter.dart';

/// A saved chapter whose files have been verified on disk.
class OfflineChapterContent {
  const OfflineChapterContent({
    required this.directory,
    required this.manifest,
    this.text,
  });

  final String directory;
  final OfflineChapterManifest manifest;

  /// Readable text for a novel chapter.
  final String? text;

  List<Uri> get pageUris => [
    for (final name in manifest.pages) Uri.file(p.join(directory, name)),
  ];

  Uri? get videoUri {
    final name = manifest.videoFile ?? manifest.playlistFile;
    if (name == null) {
      return null;
    }
    return Uri.file(p.join(directory, name));
  }

  List<Uri> get subtitleUris => [
    for (final name in manifest.subtitleFiles)
      Uri.file(p.join(directory, name)),
  ];

  String? get videoMimeType {
    final name = manifest.videoFile ?? manifest.playlistFile;
    if (name == null) {
      return null;
    }
    final lower = name.toLowerCase();
    if (lower.endsWith('.m3u8')) {
      return 'application/x-mpegURL';
    }
    if (lower.endsWith('.webm')) {
      return 'video/webm';
    }
    if (lower.endsWith('.mkv')) {
      return 'video/x-matroska';
    }
    return 'video/mp4';
  }
}
