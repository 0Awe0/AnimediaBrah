import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/entities/update_check_result.dart';
import 'package:animediabrah/domain/entities/update_preferences.dart';
import 'package:animediabrah/domain/services/notification_service.dart';
import 'package:animediabrah/domain/services/update_check_service.dart';
import 'package:animediabrah/domain/services/update_coordinator.dart';
import 'package:animediabrah/domain/services/update_preferences_store.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _MemoryPreferences implements UpdatePreferencesStore {
  _MemoryPreferences(this.value);

  UpdatePreferences value;

  @override
  Future<UpdatePreferences> load() async => value;

  @override
  Future<void> save(UpdatePreferences preferences) async {
    value = preferences;
  }
}

class _RecordingNotifications implements NotificationService {
  int calls = 0;
  int? count;
  String? body;

  @override
  Stream<String> get routes => const Stream.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> initialRoute() async => null;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> showLibraryUpdate({
    required int newChapterCount,
    required String body,
  }) async {
    calls++;
    count = newChapterCount;
    this.body = body;
  }
}

class _TwoChapterExtractor implements ContentExtractor {
  const _TwoChapterExtractor();

  @override
  String get id => 'coordinator-test';

  @override
  String get displayName => 'Coordinator test';

  @override
  String get description => 'Returns two chapters.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    return ExtractedPage(
      url: uri,
      title: 'Lantern Letters',
      extractorId: id,
      chapters: [
        ExtractedChapter(
          title: 'Chapter 1',
          number: '1',
          url: Uri.parse('https://example.com/1'),
        ),
        ExtractedChapter(
          title: 'Chapter 2',
          number: '2',
          url: Uri.parse('https://example.com/2'),
        ),
      ],
    );
  }
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late _RecordingNotifications notifications;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
    notifications = _RecordingNotifications();

    await repository.saveEntry(
      const LibraryEntry(
        title: 'Lantern Letters',
        type: ContentType.novel,
        sourceUrl: 'https://example.com/lantern',
      ),
    );
  });

  tearDown(() => db.close());

  UpdateCoordinator coordinatorWith(_MemoryPreferences preferences) {
    return UpdateCoordinator(
      checkService: UpdateCheckService(
        registry: ExtractorRegistry(fallback: const _TwoChapterExtractor()),
        repository: repository,
        now: () => DateTime(2026, 5, 1),
      ),
      preferences: preferences,
      notifications: notifications,
    );
  }

  test('notifies with the new chapter count when enabled', () async {
    final coordinator = coordinatorWith(
      _MemoryPreferences(
        const UpdatePreferences(notificationsEnabled: true, autoCheck: true),
      ),
    );

    final result = await coordinator.check();

    expect(result.newChapterCount, 2);
    expect(notifications.calls, 1);
    expect(notifications.count, 2);
    expect(notifications.body, contains('Lantern Letters'));
  });

  test('never notifies when the user turned alerts off', () async {
    final coordinator = coordinatorWith(
      _MemoryPreferences(
        const UpdatePreferences(notificationsEnabled: false, autoCheck: true),
      ),
    );

    final result = await coordinator.check();

    expect(result.newChapterCount, 2);
    expect(notifications.calls, 0);
  });

  test(
    'checkIfEnabled skips everything when automatic checks are off',
    () async {
      final coordinator = coordinatorWith(
        _MemoryPreferences(
          const UpdatePreferences(notificationsEnabled: true, autoCheck: false),
        ),
      );

      final result = await coordinator.checkIfEnabled();

      expect(result, isNull);
      expect(notifications.calls, 0);
      expect(await repository.libraryOnce(), hasLength(1));
    },
  );

  test('checkIfEnabled runs when automatic checks are on', () async {
    final coordinator = coordinatorWith(
      _MemoryPreferences(
        const UpdatePreferences(notificationsEnabled: false, autoCheck: true),
      ),
    );

    final result = await coordinator.checkIfEnabled();

    expect(result, isA<UpdateCheckResult>());
    expect(result!.newChapterCount, 2);
  });
}
