import '../entities/download_preferences.dart';

/// Reads and writes download preferences.
abstract interface class DownloadPreferencesStore {
  Future<DownloadPreferences> load();

  Future<void> save(DownloadPreferences preferences);
}
