import 'dart:io';

import 'package:path/path.dart' as p;

import '../core/database/app_database.dart';
import '../data/downloads/connectivity_network_status.dart';
import '../data/downloads/dio_download_client.dart';
import '../data/downloads/file_download_storage.dart';
import '../data/downloads/json_download_preferences_store.dart';
import '../data/repositories/drift_download_repository.dart';
import '../data/repositories/drift_library_repository.dart';
import '../domain/services/chapter_content_service.dart';
import '../domain/services/download_manager.dart';
import '../domain/services/download_scheduler.dart';
import 'extractors.dart';
import 'providers.dart';

/// Assembles the download queue for both the UI and background isolates.
DownloadManager createDownloadManager({
  required AppDatabase database,
  DownloadScheduler scheduler = const NoopDownloadScheduler(),
  bool recoverInterruptedOnStart = true,
  Directory? profileDirectory,
}) {
  return DownloadManager(
    repository: DriftDownloadRepository(database),
    library: DriftLibraryRepository(database),
    content: ChapterContentService(registry: createExtractorRegistry()),
    client: DioDownloadClient(),
    storage: FileDownloadStorage(
      baseDirectory: profileDirectory == null
          ? null
          : Directory(p.join(profileDirectory.path, 'downloads')),
    ),
    preferences: JsonDownloadPreferencesStore(
      file: profileFile(profileDirectory, 'download_preferences.json'),
    ),
    network: ConnectivityNetworkStatus(),
    scheduler: scheduler,
    recoverInterruptedOnStart: recoverInterruptedOnStart,
  );
}
