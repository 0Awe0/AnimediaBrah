import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/storage/app_paths.dart';
import '../../domain/entities/download_preferences.dart';
import '../../domain/services/download_preferences_store.dart';

/// Persists download options as a small JSON file beside the database.
class JsonDownloadPreferencesStore implements DownloadPreferencesStore {
  JsonDownloadPreferencesStore({this.file});

  /// Test seam. Production callers use the app data folder.
  final File? file;

  Future<File> _resolveFile() async {
    final override = file;
    if (override != null) {
      return override;
    }
    final directory = await appDataDirectory();
    return File(p.join(directory.path, 'download_preferences.json'));
  }

  @override
  Future<DownloadPreferences> load() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) {
        return const DownloadPreferences();
      }
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) {
        return const DownloadPreferences();
      }
      return DownloadPreferences(
        wifiOnly: decoded['wifiOnly'] is bool
            ? decoded['wifiOnly'] as bool
            : true,
        autoDeleteFinished: decoded['autoDeleteFinished'] is bool
            ? decoded['autoDeleteFinished'] as bool
            : false,
      );
    } catch (_) {
      return const DownloadPreferences();
    }
  }

  @override
  Future<void> save(DownloadPreferences preferences) async {
    try {
      final file = await _resolveFile();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'wifiOnly': preferences.wifiOnly,
          'autoDeleteFinished': preferences.autoDeleteFinished,
        }),
        flush: true,
      );
    } catch (_) {
      // Preferences are best-effort.
    }
  }
}
