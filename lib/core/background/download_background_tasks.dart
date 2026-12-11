import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../app/download_wiring.dart';
import '../../core/database/app_database.dart';
import '../../domain/services/download_scheduler.dart';

/// Name Workmanager passes to [downloadCallbackDispatcher].
const String downloadBackgroundTask = 'animediabrah.downloads';

@pragma('vm:entry-point')
void downloadCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName != downloadBackgroundTask) {
      return true;
    }

    WidgetsFlutterBinding.ensureInitialized();
    final database = AppDatabase();
    final manager = createDownloadManager(
      database: database,
      recoverInterruptedOnStart: false,
    );

    try {
      await manager.processQueue();
      return true;
    } catch (_) {
      // Returning false lets Workmanager retry with its backoff policy.
      return false;
    } finally {
      manager.dispose();
      await database.close();
    }
  });
}

/// Asks Android's Workmanager to run the queue. Other platforms process the
/// queue while the app is open.
class WorkmanagerDownloadScheduler implements DownloadScheduler {
  const WorkmanagerDownloadScheduler();

  @override
  Future<void> requestRun() async {
    if (!Platform.isAndroid) {
      return;
    }

    try {
      await Workmanager().registerOneOffTask(
        'animediabrah-downloads',
        downloadBackgroundTask,
        existingWorkPolicy: ExistingWorkPolicy.replace,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } catch (_) {
      // The in-app queue still runs; background scheduling is best-effort.
    }
  }
}

/// Wires the background dispatcher once at app start on Android.
Future<void> initializeBackgroundDownloads() async {
  if (!Platform.isAndroid) {
    return;
  }

  try {
    await Workmanager().initialize(downloadCallbackDispatcher);
  } catch (_) {
    // A missing Workmanager registration must not block app startup.
  }
}
