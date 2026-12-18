import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/storage/app_paths.dart';
import '../../../domain/entities/reader_settings.dart';

/// Reads and writes reader preferences as a small JSON file.
///
/// The file lives beside the database in the app data folder, so reader
/// settings survive restarts without another plugin.
class ReaderSettingsStore {
  ReaderSettingsStore({this.file});

  /// Test seam. Production callers let the store find the app data folder.
  final File? file;

  Future<File> _resolveFile() async {
    final override = file;
    if (override != null) {
      return override;
    }
    final directory = await appDataDirectory();
    return File(p.join(directory.path, 'reader_settings.json'));
  }

  Future<ReaderSettings> load() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) {
        return const ReaderSettings();
      }
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) {
        return const ReaderSettings();
      }
      return _fromJson(decoded);
    } catch (_) {
      // Corrupt or unreadable settings should never block the reader.
      return const ReaderSettings();
    }
  }

  Future<void> save(ReaderSettings settings) async {
    try {
      final file = await _resolveFile();
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(_toJson(settings)), flush: true);
    } catch (_) {
      // Settings are best-effort; a failed write must not break reading.
    }
  }

  Map<String, Object?> _toJson(ReaderSettings settings) {
    return {
      'mangaLayout': settings.mangaLayout.name,
      'direction': settings.direction.name,
      'fit': settings.fit.name,
      'brightness': settings.brightness,
      'nightPages': settings.nightPages,
      'doubleTapZoom': settings.doubleTapZoom,
      'preloadPages': settings.preloadPages,
      'tapZoneAction': settings.tapZoneAction.name,
      'novelTheme': settings.novelTheme.name,
      'novelMode': settings.novelMode.name,
      'novelFontFamily': settings.novelFontFamily,
      'novelFontSize': settings.novelFontSize,
      'novelLineHeight': settings.novelLineHeight,
      'novelMargin': settings.novelMargin,
      'chapterOrder': settings.chapterOrder.name,
    };
  }

  ReaderSettings _fromJson(Map<String, dynamic> json) {
    const defaults = ReaderSettings();
    return ReaderSettings(
      mangaLayout: _enum(
        MangaLayout.values,
        json['mangaLayout'],
        defaults.mangaLayout,
      ),
      direction: _enum(
        ReadingDirection.values,
        json['direction'],
        defaults.direction,
      ),
      fit: _enum(ReaderFit.values, json['fit'], defaults.fit),
      brightness: _double(
        json['brightness'],
        defaults.brightness,
      ).clamp(0.4, 1.0),
      nightPages: _bool(json['nightPages'], defaults.nightPages),
      doubleTapZoom: _bool(json['doubleTapZoom'], defaults.doubleTapZoom),
      preloadPages: _bool(json['preloadPages'], defaults.preloadPages),
      tapZoneAction: _enum(
        TapZoneAction.values,
        json['tapZoneAction'],
        defaults.tapZoneAction,
      ),
      novelTheme: _enum(
        NovelTheme.values,
        json['novelTheme'],
        defaults.novelTheme,
      ),
      novelMode: _enum(NovelMode.values, json['novelMode'], defaults.novelMode),
      novelFontFamily: _string(
        json['novelFontFamily'],
        defaults.novelFontFamily,
      ),
      novelFontSize: _double(
        json['novelFontSize'],
        defaults.novelFontSize,
      ).clamp(14, 28),
      novelLineHeight: _double(
        json['novelLineHeight'],
        defaults.novelLineHeight,
      ).clamp(1.3, 2.2),
      novelMargin: _double(
        json['novelMargin'],
        defaults.novelMargin,
      ).clamp(12, 48),
      chapterOrder: _enum(
        ChapterOrder.values,
        json['chapterOrder'],
        defaults.chapterOrder,
      ),
    );
  }

  T _enum<T extends Enum>(List<T> values, Object? raw, T fallback) {
    if (raw is String) {
      for (final value in values) {
        if (value.name == raw) {
          return value;
        }
      }
    }
    return fallback;
  }

  double _double(Object? raw, double fallback) =>
      raw is num ? raw.toDouble() : fallback;

  bool _bool(Object? raw, bool fallback) => raw is bool ? raw : fallback;

  String _string(Object? raw, String fallback) =>
      raw is String && raw.isNotEmpty ? raw : fallback;
}
