import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/storage/app_paths.dart';
import '../../domain/entities/update_preferences.dart';
import '../../domain/services/update_preferences_store.dart';

/// Persists update-check options as a small JSON file beside the database.
class JsonUpdatePreferencesStore implements UpdatePreferencesStore {
  JsonUpdatePreferencesStore({this.file});

  /// Test seam. Production callers use the app data folder.
  final File? file;

  Future<File> _resolveFile() async {
    final override = file;
    if (override != null) {
      return override;
    }
    final directory = await appDataDirectory();
    return File(p.join(directory.path, 'update_preferences.json'));
  }

  @override
  Future<UpdatePreferences> load() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) {
        return const UpdatePreferences();
      }
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) {
        return const UpdatePreferences();
      }
      return UpdatePreferences(
        notificationsEnabled: decoded['notificationsEnabled'] is bool
            ? decoded['notificationsEnabled'] as bool
            : false,
        autoCheck: decoded['autoCheck'] is bool
            ? decoded['autoCheck'] as bool
            : true,
      );
    } catch (_) {
      return const UpdatePreferences();
    }
  }

  @override
  Future<void> save(UpdatePreferences preferences) async {
    try {
      final file = await _resolveFile();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'notificationsEnabled': preferences.notificationsEnabled,
          'autoCheck': preferences.autoCheck,
        }),
        flush: true,
      );
    } catch (_) {
      // Preferences are best-effort.
    }
  }
}
