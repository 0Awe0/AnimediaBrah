/// Platform notifications used for new chapters and episodes.
abstract interface class NotificationService {
  /// Prepares the platform channel. Safe to call more than once.
  Future<void> initialize();

  /// Asks the platform for permission. Returns true when allowed.
  Future<bool> requestPermission();

  /// Shows one summary notification for the latest update check.
  Future<void> showLibraryUpdate({
    required int newChapterCount,
    required String body,
  });
}
