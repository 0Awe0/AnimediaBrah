import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/download_wiring.dart';
import '../../../app/providers.dart';
import '../../../core/background/download_background_tasks.dart';
import '../../../data/downloads/json_download_preferences_store.dart';
import '../../../domain/entities/download_preferences.dart';
import '../../../domain/entities/download_task.dart';
import '../../../domain/services/download_manager.dart';
import '../../../domain/services/download_preferences_store.dart';

/// Download options, persisted beside the database.
final downloadPreferencesStoreProvider = Provider<DownloadPreferencesStore>((
  ref,
) {
  return JsonDownloadPreferencesStore();
});

/// The queue used by the app. The background isolate builds its own manager.
final downloadManagerProvider = Provider<DownloadManager>((ref) {
  final manager = createDownloadManager(
    database: ref.watch(appDatabaseProvider),
    scheduler: const WorkmanagerDownloadScheduler(),
  );
  ref.onDispose(manager.dispose);
  return manager;
});

/// Every queued, active, and finished download, oldest first.
final downloadsProvider = StreamProvider<List<DownloadTask>>((ref) {
  return ref.watch(downloadManagerProvider).watchDownloads();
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
