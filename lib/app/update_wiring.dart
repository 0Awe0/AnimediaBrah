import '../core/database/app_database.dart';
import '../core/services/local_notification_service.dart';
import '../data/repositories/drift_library_repository.dart';
import '../data/updates/json_update_preferences_store.dart';
import '../domain/services/notification_service.dart';
import '../domain/services/update_check_service.dart';
import '../domain/services/update_coordinator.dart';
import 'extractors.dart';

/// Builds the update checker for both the UI and background isolates.
UpdateCheckService createUpdateCheckService({required AppDatabase database}) {
  return UpdateCheckService(
    registry: createExtractorRegistry(),
    repository: DriftLibraryRepository(database),
  );
}

/// Builds a coordinator with the default notification channel.
UpdateCoordinator createUpdateCoordinator({
  required AppDatabase database,
  NotificationService? notifications,
}) {
  return UpdateCoordinator(
    checkService: createUpdateCheckService(database: database),
    preferences: JsonUpdatePreferencesStore(),
    notifications: notifications ?? LocalNotificationService(),
  );
}
