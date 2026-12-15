import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/download_preferences.dart';
import 'package:animediabrah/domain/entities/download_task.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/download_manager.dart';
import 'package:animediabrah/domain/services/download_preferences_store.dart';
import 'package:animediabrah/features/downloads/presentation/download_providers.dart';
import 'package:animediabrah/features/downloads/presentation/downloads_screen.dart';

class _FakeManager implements DownloadManager {
  final List<String> calls = [];

  @override
  bool get recoverInterruptedOnStart => true;

  @override
  Stream<List<DownloadTask>> watchDownloads() => const Stream.empty();

  @override
  Future<List<DownloadTask>> downloadsOnce() async => const [];

  @override
  Future<DownloadTask?> findForChapter(int chapterId) async => null;

  @override
  Future<DownloadTask> enqueue({
    required LibraryEntry entry,
    required Chapter chapter,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<void> processQueue() async {}

  @override
  Future<void> pause(int id) async => calls.add('pause:$id');

  @override
  Future<int> pauseAll() async {
    calls.add('pauseAll');
    return 2;
  }

  @override
  Future<int> resumePaused() async {
    calls.add('resumeAll');
    return 2;
  }

  @override
  Future<void> resume(int id) async => calls.add('resume:$id');

  @override
  Future<void> retry(int id) async => calls.add('retry:$id');

  @override
  Future<void> remove(int id) async => calls.add('remove:$id');

  @override
  Future<void> autoDeleteIfFinished(int? chapterId) async {}

  @override
  void dispose() {}
}

class _MemoryPreferences implements DownloadPreferencesStore {
  DownloadPreferences value = const DownloadPreferences();

  @override
  Future<DownloadPreferences> load() async => value;

  @override
  Future<void> save(DownloadPreferences preferences) async {
    value = preferences;
  }
}

DownloadTask _task({
  required int id,
  required String chapterTitle,
  DownloadStatus status = DownloadStatus.completed,
  ContentType type = ContentType.manga,
  double progress = 0,
  int bytes = 1024 * 1024,
  int libraryId = 1,
}) {
  return DownloadTask(
    id: id,
    libraryId: libraryId,
    chapterId: id + 100,
    entryTitle: 'The Lantern Library',
    chapterTitle: chapterTitle,
    type: type,
    status: status,
    progress: progress,
    bytesDownloaded: bytes,
    bytesTotal: bytes,
    error: status == DownloadStatus.failed ? 'The page is having a nap.' : null,
  );
}

void main() {
  late _FakeManager manager;
  late _MemoryPreferences preferences;

  setUp(() {
    manager = _FakeManager();
    preferences = _MemoryPreferences();
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    List<DownloadTask> tasks, {
    Set<int> hiddenIds = const {},
  }) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadsProvider.overrideWith((ref) => Stream.value(tasks)),
          hiddenDownloadLibraryIdsProvider.overrideWithValue(hiddenIds),
          downloadManagerProvider.overrideWithValue(manager),
          downloadPreferencesStoreProvider.overrideWithValue(preferences),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const DownloadsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an empty queue keeps the friendly empty state', (tester) async {
    await pumpScreen(tester, const []);

    expect(find.text('Nothing downloaded yet'), findsOneWidget);
    expect(find.text('Find something to save'), findsOneWidget);
    expect(find.byKey(const Key('downloads-manage-storage')), findsNothing);
  });

  testWidgets('shows the storage meter and grouped queue rows', (tester) async {
    await pumpScreen(tester, [
      _task(
        id: 1,
        chapterTitle: 'Chapter 12',
        status: DownloadStatus.downloading,
        progress: 0.42,
        bytes: 420 * 1024,
      ),
      _task(
        id: 2,
        chapterTitle: 'Chapter 4',
        status: DownloadStatus.paused,
        progress: 0.2,
        bytes: 200 * 1024,
      ),
      _task(
        id: 3,
        chapterTitle: 'Chapter 7',
        status: DownloadStatus.failed,
        bytes: 10 * 1024,
      ),
      _task(id: 4, chapterTitle: 'Chapter 1'),
    ]);

    expect(find.text('Downloading'), findsOneWidget);
    expect(find.text('Paused'), findsWidgets);
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Saved offline'), findsWidgets);
    expect(find.text('Downloading 42%'), findsOneWidget);
    expect(find.text('Paused 20%'), findsOneWidget);
    expect(find.text('The page is having a nap.'), findsOneWidget);
    expect(find.text('Saved for offline · 1.0 MB'), findsOneWidget);
    expect(find.byKey(const Key('downloads-storage-total')), findsOneWidget);
  });

  testWidgets('pause, resume, retry, and remove call the queue', (
    tester,
  ) async {
    await pumpScreen(tester, [
      _task(
        id: 1,
        chapterTitle: 'Chapter 12',
        status: DownloadStatus.downloading,
        progress: 0.42,
      ),
      _task(
        id: 2,
        chapterTitle: 'Chapter 4',
        status: DownloadStatus.paused,
        progress: 0.2,
      ),
      _task(id: 3, chapterTitle: 'Chapter 7', status: DownloadStatus.failed),
      _task(id: 4, chapterTitle: 'Chapter 1'),
    ]);

    await tester.tap(find.byKey(const ValueKey('download-toggle-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('download-toggle-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('download-retry-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('download-remove-4')));
    await tester.pumpAndSettle();

    expect(manager.calls, ['pause:1', 'resume:2', 'retry:3', 'remove:4']);
  });

  testWidgets('pause all and resume all buttons call the queue', (
    tester,
  ) async {
    await pumpScreen(tester, [
      _task(id: 1, chapterTitle: 'Chapter 12', status: DownloadStatus.queued),
      _task(id: 2, chapterTitle: 'Chapter 4', status: DownloadStatus.paused),
    ]);

    await tester.tap(find.byKey(const Key('downloads-pause-all')));
    await tester.pumpAndSettle();
    expect(find.text('Paused 2 downloads.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('downloads-resume-all')));
    await tester.pumpAndSettle();
    expect(find.text('Resumed 2 downloads.'), findsOneWidget);
    expect(manager.calls, ['pauseAll', 'resumeAll']);
  });

  testWidgets('the storage manager clears finished downloads', (tester) async {
    await pumpScreen(tester, [
      _task(id: 4, chapterTitle: 'Chapter 1', bytes: 2 * 1024 * 1024),
      _task(id: 5, chapterTitle: 'Chapter 2', bytes: 3 * 1024 * 1024),
    ]);

    await tester.tap(find.byKey(const Key('downloads-manage-storage')));
    await tester.pumpAndSettle();

    expect(find.text('Storage manager'), findsOneWidget);
    expect(find.text('5.0 MB across 2 downloads'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('storage-clear-completed')),
        matching: find.text('Clear'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Remove finished downloads?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('storage-confirm')));
    await tester.pumpAndSettle();

    expect(manager.calls, ['remove:4', 'remove:5']);
    expect(find.text('Removed 2 downloads.'), findsOneWidget);
  });

  testWidgets('storage options persist Wi-Fi and auto-delete choices', (
    tester,
  ) async {
    await pumpScreen(tester, [_task(id: 4, chapterTitle: 'Chapter 1')]);

    await tester.tap(find.byKey(const Key('downloads-manage-storage')));
    await tester.pumpAndSettle();

    expect(preferences.value.wifiOnly, isTrue);
    expect(preferences.value.autoDeleteFinished, isFalse);

    await tester.tap(find.byKey(const Key('storage-wifi-switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage-autodelete-switch')));
    await tester.pumpAndSettle();

    expect(preferences.value.wifiOnly, isFalse);
    expect(preferences.value.autoDeleteFinished, isTrue);
  });

  testWidgets('hidden downloads still count and can be cleared', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      [
        _task(id: 4, chapterTitle: 'Chapter 1', bytes: 2 * 1024 * 1024),
        _task(
          id: 6,
          chapterTitle: 'Bonus chapter',
          bytes: 3 * 1024 * 1024,
          libraryId: 2,
        ),
      ],
      hiddenIds: {2},
    );

    expect(find.byKey(const Key('downloads-hidden-notice')), findsOneWidget);
    expect(find.textContaining('1 download is hidden'), findsOneWidget);
    expect(find.text('Saved for offline · 2.0 MB'), findsOneWidget);

    await tester.tap(find.byKey(const Key('downloads-manage-storage')));
    await tester.pumpAndSettle();

    expect(find.text('5.0 MB across 2 downloads'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('storage-clear-completed')),
        matching: find.text('Clear'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('storage-confirm')));
    await tester.pumpAndSettle();

    expect(manager.calls, ['remove:4', 'remove:6']);
  });

  testWidgets('only hidden downloads keep the queue out of the empty state', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      [_task(id: 6, chapterTitle: 'Bonus chapter', libraryId: 2)],
      hiddenIds: {2},
    );

    expect(find.text('Nothing downloaded yet'), findsNothing);
    expect(find.byKey(const Key('downloads-hidden-notice')), findsOneWidget);
    expect(find.textContaining('1 download is hidden'), findsOneWidget);
  });
}
