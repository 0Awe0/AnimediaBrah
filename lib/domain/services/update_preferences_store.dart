import '../entities/update_preferences.dart';

/// Reads and writes update-check preferences.
abstract interface class UpdatePreferencesStore {
  Future<UpdatePreferences> load();

  Future<void> save(UpdatePreferences preferences);
}
