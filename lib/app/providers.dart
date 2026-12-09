import 'package:animediabrah_extractors/animediabrah_extractors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/platform/shared_link_service.dart';
import '../data/repositories/drift_library_repository.dart';
import '../domain/repositories/library_repository.dart';
import '../domain/services/chapter_content_service.dart';
import '../domain/services/content_type_detector.dart';
import '../domain/services/link_import_service.dart';

/// Long-lived database handle. Closed when the root provider scope disposes.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return DriftLibraryRepository(ref.watch(appDatabaseProvider));
});

/// Link extractors. Site-specific plugins register themselves here as they are
/// added; the generic HTML parser is always the fallback. The sample parser
/// only claims the reserved `demo.animediabrah.example` host and shows where
/// real plugins plug in.
final extractorRegistryProvider = Provider<ExtractorRegistry>((ref) {
  return ExtractorRegistry()..register(SampleSiteExtractor());
});

final contentTypeDetectorProvider = Provider<ContentTypeDetector>((ref) {
  return const ContentTypeDetector();
});

final chapterContentServiceProvider = Provider<ChapterContentService>((ref) {
  return ChapterContentService(registry: ref.watch(extractorRegistryProvider));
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
