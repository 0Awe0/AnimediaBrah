import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/download_wiring.dart';
import '../../../app/providers.dart';
import '../../../core/background/download_background_tasks.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../data/downloads/json_download_preferences_store.dart';
import '../../../domain/entities/download_preferences.dart';
import '../../../domain/entities/download_task.dart';
import '../../../domain/services/download_manager.dart';
import '../../../domain/services/download_preferences_store.dart';
import '../../../domain/services/download_scheduler.dart';
import '../domain/download_storage_summary.dart';
import '../../library/presentation/library_providers.dart';

/// Download options, persisted beside the database.
final downloadPreferencesStoreProvider = Provider<DownloadPreferencesStore>((
  ref,
) {
  return JsonDownloadPreferencesStore(
    file: profileFile(
      ref.watch(profileDirectoryProvider),
      'download_preferences.json',
    ),
  );
});

/// The queue used by the app. The background isolate builds its own manager.
final downloadManagerProvider = Provider<DownloadManager>((ref) {
  final manager = createDownloadManager(
    database: ref.watch(appDatabaseProvider),
    profileDirectory: ref.watch(profileDirectoryProvider),
    scheduler: ref.watch(profileDirectoryProvider) == null
        ? const WorkmanagerDownloadScheduler()
        : const NoopDownloadScheduler(),
  );
  ref.onDispose(manager.dispose);
  return manager;
});

/// Every queued, active, and finished download, oldest first.
final downloadsProvider = StreamProvider<List<DownloadTask>>((ref) async* {
  final manager = ref.watch(downloadManagerProvider);
  if (ref.watch(showAdultContentProvider)) {
    yield* manager.watchDownloads();
    return;
  }
  final entries = await ref.watch(libraryEntriesProvider.future);
  final hidden = {
    for (final entry in entries)
      if (entry.isAdult) entry.id,
  };
  yield* manager.watchDownloads().map(
    (tasks) => tasks.where((task) => !hidden.contains(task.libraryId)).toList(),
  );
});

/// Storage totals for the meter and the storage manager.
final downloadStorageSummaryProvider = Provider<DownloadStorageSummary>((ref) {
  final tasks =
      ref.watch(downloadsProvider).asData?.value ?? const <DownloadTask>[];
  return DownloadStorageSummary.fromTasks(tasks);
});

/// Downloads grouped for the sectioned queue list.
class DownloadGroups {
  const DownloadGroups({
    this.active = const [],
    this.paused = const [],
    this.failed = const [],
    this.completed = const [],
  });

  factory DownloadGroups.fromTasks(List<DownloadTask> tasks) {
    final active = <DownloadTask>[];
    final paused = <DownloadTask>[];
    final failed = <DownloadTask>[];
    final completed = <DownloadTask>[];

    for (final task in tasks) {
      switch (task.status) {
        case DownloadStatus.queued || DownloadStatus.downloading:
          active.add(task);
        case DownloadStatus.paused:
          paused.add(task);
        case DownloadStatus.failed:
          failed.add(task);
        case DownloadStatus.completed:
          completed.add(task);
      }
    }

    DateTime newest(DownloadTask task) =>
        task.updatedAt ?? task.createdAt ?? DateTime(0);

    completed.sort((a, b) => newest(b).compareTo(newest(a)));
    failed.sort((a, b) => newest(b).compareTo(newest(a)));
    paused.sort((a, b) => newest(b).compareTo(newest(a)));

    return DownloadGroups(
      active: List.unmodifiable(active),
      paused: List.unmodifiable(paused),
      failed: List.unmodifiable(failed),
      completed: List.unmodifiable(completed),
    );
  }

  final List<DownloadTask> active;
  final List<DownloadTask> paused;
  final List<DownloadTask> failed;
  final List<DownloadTask> completed;

  bool get isEmpty =>
      active.isEmpty && paused.isEmpty && failed.isEmpty && completed.isEmpty;

  int get length =>
      active.length + paused.length + failed.length + completed.length;
}

final downloadGroupsProvider = Provider<DownloadGroups>((ref) {
  final tasks =
      ref.watch(downloadsProvider).asData?.value ?? const <DownloadTask>[];
  return DownloadGroups.fromTasks(tasks);
});

/// Finds the download row for a chapter, if the user queued one.
DownloadTask? downloadForChapter(List<DownloadTask> downloads, int? chapterId) {
  if (chapterId == null) {
    return null;
  }
  for (final task in downloads) {
    if (task.chapterId == chapterId) {
      return task;
    }
  }
  return null;
}

/// Download preferences, loaded from disk and saved on every change.
class DownloadPreferencesController extends Notifier<DownloadPreferences> {
  late final DownloadPreferencesStore _store;
  bool _loaded = false;
  bool _touched = false;
  DownloadPreferences _latest = const DownloadPreferences();

  @override
  DownloadPreferences build() {
    _store = ref.read(downloadPreferencesStoreProvider);
    Future.microtask(_load);
    ref.onDispose(() {
      if (_loaded) {
        unawaited(_store.save(_latest));
      }
    });
    return const DownloadPreferences();
  }

  Future<void> _load() async {
    final loaded = await _store.load();
    if (!_loaded && !_touched && ref.mounted) {
      _latest = loaded;
      state = loaded;
    }
    _loaded = true;
  }

  void setWifiOnly(bool value) {
    _touched = true;
    _latest = _latest.copyWith(wifiOnly: value);
    state = _latest;
    unawaited(_store.save(_latest));
  }

  void setAutoDeleteFinished(bool value) {
    _touched = true;
    _latest = _latest.copyWith(autoDeleteFinished: value);
    state = _latest;
    unawaited(_store.save(_latest));
  }
}

final downloadPreferencesProvider =
    NotifierProvider<DownloadPreferencesController, DownloadPreferences>(
      DownloadPreferencesController.new,
    );
