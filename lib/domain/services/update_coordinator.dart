import '../entities/update_check_result.dart';
import 'notification_service.dart';
import 'update_check_service.dart';
import 'update_preferences_store.dart';

/// Runs checks, respects preferences, and sends one tidy notification.
class UpdateCoordinator {
  const UpdateCoordinator({
    required this.checkService,
    required this.preferences,
    required this.notifications,
  });

  final UpdateCheckService checkService;
  final UpdatePreferencesStore preferences;
  final NotificationService notifications;

  /// Checks the whole library and notifies about new chapters when enabled.
  Future<UpdateCheckResult> check({bool notify = true}) async {
    final prefs = await preferences.load();
    final result = await checkService.checkAll();

    if (notify && prefs.notificationsEnabled && result.newChapterCount > 0) {
      try {
        await notifications.showLibraryUpdate(
          newChapterCount: result.newChapterCount,
          body: _notificationBody(result),
        );
      } catch (_) {
        // A blocked or missing notification channel must not fail the check.
      }
    }

    return result;
  }

  /// Runs a check only when the user left automatic checks enabled.
  Future<UpdateCheckResult?> checkIfEnabled() async {
    final prefs = await preferences.load();
    if (!prefs.autoCheck) {
      return null;
    }
    return check();
  }

  String _notificationBody(UpdateCheckResult result) {
    final total = result.newChapterCount;
    final chapterWord = total == 1 ? 'chapter' : 'chapters';
    final first = result.updates.first;

    if (result.updates.length == 1) {
      final suffix = first.newChapterTitles.isEmpty
          ? ''
          : ' Starting with ${first.newChapterTitles.last}.';
      return '$total new $chapterWord in ${first.entry.title}.$suffix';
    }

    final others = result.updates.length - 1;
    final otherWord = others == 1 ? 'title' : 'titles';
    return '$total new $chapterWord across ${result.updates.length} titles, '
        'including ${first.entry.title} and $others more $otherWord.';
  }
}
