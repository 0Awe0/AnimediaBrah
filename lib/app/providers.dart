import 'dart:io';

import 'package:animediabrah_extractors/animediabrah_extractors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../core/database/app_database.dart';
import '../core/platform/shared_link_service.dart';
import '../data/downloads/file_offline_content_store.dart';
import '../data/repositories/drift_collection_repository.dart';
import '../data/repositories/drift_download_repository.dart';
import '../data/repositories/drift_library_repository.dart';
import '../domain/repositories/collection_repository.dart';
import '../domain/repositories/download_repository.dart';
import '../domain/repositories/library_repository.dart';
import '../domain/services/chapter_content_service.dart';
import '../domain/services/chapter_media_resolver.dart';
import '../domain/services/content_type_detector.dart';
import '../domain/services/link_import_service.dart';
import '../domain/services/offline_content_store.dart';
import 'extractors.dart';

final profileDirectoryProvider = Provider<Directory?>((ref) => null);

File? profileFile(Directory? directory, String name) =>
    directory == null ? null : File(p.join(directory.path, name));

/// Long-lived database handle. Closed when the root provider scope disposes.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final directory = ref.watch(profileDirectoryProvider);
  final database = directory == null
      ? AppDatabase()
      : AppDatabase.inDirectory(directory);
  ref.onDispose(database.close);
  return database;
});

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return DriftLibraryRepository(ref.watch(appDatabaseProvider));
});

final collectionRepositoryProvider = Provider<CollectionRepository>((ref) {
  return DriftCollectionRepository(ref.watch(appDatabaseProvider));
});

/// Link extractors. Site-specific plugins register themselves here as they are
/// added; the generic HTML parser is always the fallback. The sample parser
/// only claims the reserved `demo.animediabrah.example` host and shows where
/// real plugins plug in.
final extractorRegistryProvider = Provider<ExtractorRegistry>((ref) {
  return createExtractorRegistry();
});

final contentTypeDetectorProvider = Provider<ContentTypeDetector>((ref) {
  return const ContentTypeDetector();
});

final chapterContentServiceProvider = Provider<ChapterContentService>((ref) {
  return ChapterContentService(registry: ref.watch(extractorRegistryProvider));
});

final downloadRepositoryProvider = Provider<DownloadRepository>((ref) {
  return DriftDownloadRepository(ref.watch(appDatabaseProvider));
});

final offlineContentStoreProvider = Provider<OfflineContentStore>((ref) {
  return FileOfflineContentStore(ref.watch(downloadRepositoryProvider));
});

/// Readers ask this resolver first for a saved copy, then for the network.
final chapterMediaResolverProvider = Provider<ChapterMediaResolver>((ref) {
  return ChapterMediaResolver(
    online: ref.watch(chapterContentServiceProvider),
    offline: (chapterId) =>
        ref.read(offlineContentStoreProvider).forChapter(chapterId),
  );
});

final linkImportServiceProvider = Provider<LinkImportService>((ref) {
  return LinkImportService(
    registry: ref.watch(extractorRegistryProvider),
    detector: ref.watch(contentTypeDetectorProvider),
    repository: ref.watch(libraryRepositoryProvider),
  );
});

/// Android share-to-app bridge; a no-op elsewhere.
final sharedLinkServiceProvider = Provider<SharedLinkService>((ref) {
  return SharedLinkService();
});
