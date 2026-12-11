import 'content_type.dart';

/// The on-disk description of a saved chapter.
///
/// Paths are stored relative to the chapter directory so the app data folder
/// can move without breaking saved downloads.
class OfflineChapterManifest {
  const OfflineChapterManifest({
    required this.type,
    required this.title,
    this.pages = const [],
    this.textFile,
    this.videoFile,
    this.playlistFile,
    this.subtitleFiles = const [],
    this.savedAt,
  });

  final ContentType type;
  final String title;
  final List<String> pages;
  final String? textFile;
  final String? videoFile;
  final String? playlistFile;
  final List<String> subtitleFiles;
  final DateTime? savedAt;

  Map<String, Object?> toJson() {
    return {
      'version': 1,
      'type': type.name,
      'title': title,
      'pages': pages,
      'textFile': textFile,
      'videoFile': videoFile,
      'playlistFile': playlistFile,
      'subtitleFiles': subtitleFiles,
      'savedAt': savedAt?.toIso8601String(),
    };
  }

  static OfflineChapterManifest? fromJson(Map<String, dynamic> json) {
    final type = ContentType.fromName(json['type'] as String?);
    final title = json['title'];
    if (type == null || title is! String) {
      return null;
    }

    return OfflineChapterManifest(
      type: type,
      title: title,
      pages: _stringList(json['pages']),
      textFile: _stringOrNull(json['textFile']),
      videoFile: _stringOrNull(json['videoFile']),
      playlistFile: _stringOrNull(json['playlistFile']),
      subtitleFiles: _stringList(json['subtitleFiles']),
      savedAt: DateTime.tryParse(json['savedAt'] as String? ?? ''),
    );
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) {
      return const [];
    }
    return raw.whereType<String>().toList(growable: false);
  }

  static String? _stringOrNull(Object? raw) =>
      raw is String && raw.isNotEmpty ? raw : null;
}
