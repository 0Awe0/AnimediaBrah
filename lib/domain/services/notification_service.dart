/// Platform notifications used for new chapters and episodes.
abstract interface class NotificationService {
  /// In-app routes requested by tapping a notification while the app runs.
  Stream<String> get routes;

  /// Prepares the platform channel. Safe to call more than once.
  Future<void> initialize();

  /// Asks the platform for permission. Returns true when allowed.
  Future<bool> requestPermission();

  /// Shows one summary notification for the latest update check.
  Future<void> showLibraryUpdate({
    required int newChapterCount,
    required String body,
  });

  /// The route to open when a notification launched the app, if any.
  ///
  /// Call once during startup. Warm taps arrive on [routes] instead.
  Future<String?> initialRoute();
}
