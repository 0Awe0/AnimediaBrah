import 'library_entry.dart';

/// One title that gained chapters or episodes during a check.
class EntryUpdate {
  const EntryUpdate({
    required this.entry,
    required this.newChapterCount,
    this.newChapterTitles = const [],
  });

  final LibraryEntry entry;
  final int newChapterCount;

  /// The newest titles, used for notification copy and the updates sheet.
  final List<String> newChapterTitles;
}

/// A title whose page could not be read. One failure never stops the check.
class UpdateCheckFailure {
  const UpdateCheckFailure({required this.entry, required this.message});

  final LibraryEntry entry;
  final String message;
}

/// The outcome of checking every title in the library.
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.checkedAt,
    this.updates = const [],
    this.failures = const [],
  });

  final DateTime checkedAt;
  final List<EntryUpdate> updates;
  final List<UpdateCheckFailure> failures;

  bool get hasUpdates => updates.isNotEmpty;

  int get newChapterCount =>
      updates.fold(0, (total, update) => total + update.newChapterCount);

  int get checkedCount => updates.length + failures.length;

  bool get isClean => updates.isEmpty && failures.isEmpty;
}
