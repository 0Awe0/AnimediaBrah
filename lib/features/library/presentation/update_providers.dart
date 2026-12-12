import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/services/local_notification_service.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../data/updates/json_update_preferences_store.dart';
import '../../../domain/entities/update_check_result.dart';
import '../../../domain/entities/update_preferences.dart';
import '../../../domain/services/notification_service.dart';
import '../../../domain/services/update_check_service.dart';
import '../../../domain/services/update_coordinator.dart';
import '../../../domain/services/update_preferences_store.dart';

/// Update options, persisted beside the database.
final updatePreferencesStoreProvider = Provider<UpdatePreferencesStore>((ref) {
  return JsonUpdatePreferencesStore(
    file: profileFile(
      ref.watch(profileDirectoryProvider),
      'update_preferences.json',
    ),
  );
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return LocalNotificationService();
});

final updateCheckServiceProvider = Provider<UpdateCheckService>((ref) {
  return UpdateCheckService(
    registry: ref.watch(extractorRegistryProvider),
    repository: ref.watch(libraryRepositoryProvider),
    includeAdult: ref.watch(showAdultContentProvider),
  );
});

final updateCoordinatorProvider = Provider<UpdateCoordinator>((ref) {
  return UpdateCoordinator(
    checkService: ref.watch(updateCheckServiceProvider),
    preferences: ref.watch(updatePreferencesStoreProvider),
    notifications: ref.watch(notificationServiceProvider),
  );
});

/// Set false in widget tests so opening the library never hits the network.
final autoCheckOnLibraryOpenProvider = Provider<bool>((ref) => true);

/// The latest check state for the library header and updates sheet.
class UpdateCheckState {
  const UpdateCheckState({this.checking = false, this.result, this.error});

  final bool checking;
  final UpdateCheckResult? result;
  final String? error;

  bool get hasResult => result != null;
}

class UpdateCheckController extends Notifier<UpdateCheckState> {
  bool _autoChecked = false;

  @override
  UpdateCheckState build() => const UpdateCheckState();

  Future<UpdateCheckResult?> checkNow() async {
    if (state.checking) {
      return state.result;
    }

    final previous = state.result;
    state = UpdateCheckState(checking: true, result: previous);

    try {
      final result = await ref.read(updateCoordinatorProvider).check();
      state = UpdateCheckState(result: result);
      return result;
    } catch (_) {
      state = UpdateCheckState(
        result: previous,
        error: 'The update check could not finish. Try again in a moment.',
      );
      return null;
    }
  }

  /// Runs once per app session when the library opens and auto-check is on.
  Future<void> autoCheck() async {
    if (_autoChecked || !ref.read(autoCheckOnLibraryOpenProvider)) {
      return;
    }
    _autoChecked = true;

    final preferences = await ref.read(updatePreferencesStoreProvider).load();
    if (!preferences.autoCheck) {
      return;
    }
    await checkNow();
  }
}

final updateCheckProvider =
    NotifierProvider<UpdateCheckController, UpdateCheckState>(
      UpdateCheckController.new,
    );

/// Update preferences, loaded from disk and saved on every change.
class UpdatePreferencesController extends Notifier<UpdatePreferences> {
  late final UpdatePreferencesStore _store;
  bool _loaded = false;
  bool _touched = false;
  UpdatePreferences _latest = const UpdatePreferences();

  @override
  UpdatePreferences build() {
    _store = ref.read(updatePreferencesStoreProvider);
    Future.microtask(_load);
    ref.onDispose(() {
      if (_loaded) {
        unawaited(_store.save(_latest));
      }
    });
    return const UpdatePreferences();
  }

  Future<void> _load() async {
    final loaded = await _store.load();
    if (!_loaded && !_touched && ref.mounted) {
      _latest = loaded;
      state = loaded;
    }
    _loaded = true;
  }

  /// Turns notifications on only when the platform grants permission.
  Future<bool> setNotificationsEnabled(bool value) async {
    if (value) {
      final granted = await ref
          .read(notificationServiceProvider)
          .requestPermission();
      if (!granted) {
        return false;
      }
    }

    _touched = true;
    _latest = _latest.copyWith(notificationsEnabled: value);
    state = _latest;
    unawaited(_store.save(_latest));
    return true;
  }

  void setAutoCheck(bool value) {
    _touched = true;
    _latest = _latest.copyWith(autoCheck: value);
    state = _latest;
    unawaited(_store.save(_latest));
  }
}

final updatePreferencesProvider =
    NotifierProvider<UpdatePreferencesController, UpdatePreferences>(
      UpdatePreferencesController.new,
    );
