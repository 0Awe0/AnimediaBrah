/// Preferences that shape update checks and their notifications.
class UpdatePreferences {
  const UpdatePreferences({
    this.notificationsEnabled = false,
    this.autoCheck = true,
  });

  /// Show a system notification when new chapters or episodes are found.
  ///
  /// Off by default so the first notification comes after the user opts in.
  final bool notificationsEnabled;

  /// Check the library when it opens and with the periodic background task.
  final bool autoCheck;

  UpdatePreferences copyWith({bool? notificationsEnabled, bool? autoCheck}) {
    return UpdatePreferences(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      autoCheck: autoCheck ?? this.autoCheck,
    );
  }
}
