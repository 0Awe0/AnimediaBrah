import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/storage/reader_settings_store.dart';
import 'package:animediabrah/core/theme/app_icons.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/core/theme/theme_controller.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/download_task.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/download_manager.dart';
import 'package:animediabrah/features/downloads/presentation/download_providers.dart';
import 'package:animediabrah/features/library/domain/library_item.dart';
import 'package:animediabrah/features/library/presentation/library_detail_screen.dart';
import 'package:animediabrah/features/library/presentation/library_providers.dart';
import 'package:animediabrah/features/library/presentation/library_screen.dart';
import 'package:animediabrah/features/library/presentation/update_providers.dart';
import 'package:animediabrah/features/library/presentation/widgets/library_card.dart';
import 'package:animediabrah/features/reader/presentation/reader_settings.dart';

class _MemorySettingsStore extends ReaderSettingsStore {
  ReaderSettings saved = const ReaderSettings();

  @override
  Future<ReaderSettings> load() async => saved;

  @override
  Future<void> save(ReaderSettings settings) async {
    saved = settings;
  }
}

class _ChapterQueue implements DownloadManager {
  final chapters = <Chapter>[];

  @override
  Future<DownloadTask> enqueue({
    required LibraryEntry entry,
    required Chapter chapter,
  }) async {
    chapters.add(chapter);
    return DownloadTask(
      libraryId: entry.id!,
      chapterId: chapter.id!,
      entryTitle: entry.title,
      chapterTitle: chapter.title,
      type: entry.type,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);

    final mangaId = await repository.saveEntry(
      const LibraryEntry(
        title: 'Sakura Static',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/sakura',
        coverUrl: 'https://example.com/sakura/cover.jpg',
        category: 'Romance',
        tags: ['school'],
        isFavorite: true,
      ),
    );
    await repository.replaceChapters(mangaId, const [
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        thumbnailUrl: 'https://example.com/sakura/chapter-1.jpg',
      ),
      ChapterDraft(title: 'Chapter 2', number: '2'),
    ]);
    final mangaChapters = await repository.chaptersFor(mangaId);
    await repository.saveProgress(
      libraryId: mangaId,
      chapterId: mangaChapters.first.id!,
      progress: 0.5,
    );
    await repository.setChapterDownloaded(mangaChapters.last.id!, true);

    final novelId = await repository.saveEntry(
      const LibraryEntry(
        title: 'Lantern Letters',
        type: ContentType.novel,
        sourceUrl: 'https://example.com/lantern',
        category: 'Cozy',
        tags: ['letters'],
      ),
    );
    await repository.replaceChapters(novelId, const [
      ChapterDraft(title: 'Chapter 1', number: '1'),
    ]);

    final animeId = await repository.saveEntry(
      const LibraryEntry(
        title: 'Night Signal',
        type: ContentType.anime,
        sourceUrl: 'https://example.com/signal',
        category: 'Mystery',
        isAdult: true,
      ),
    );
    await repository.replaceChapters(animeId, const [
      ChapterDraft(title: 'Episode 1', number: '1'),
    ]);
  });

  tearDown(() => db.close());

  Future<void> pumpLibrary(WidgetTester tester, {bool showAdult = true}) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          autoCheckOnLibraryOpenProvider.overrideWithValue(false),
          if (showAdult) showAdultContentProvider.overrideWithValue(true),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const LibraryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  /// Unmounts the screen and lets Drift's stream cleanup timers run.
  Future<void> closeLibrary(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('content type choices wrap on a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 520);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final entry = (await repository.libraryOnce()).firstWhere(
      (entry) => entry.type == ContentType.manga,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          libraryOverviewProvider.overrideWithValue(
            AsyncData([LibraryItem(entry: entry)]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: LibraryDetailScreen(libraryId: entry.id!),
        ),
      ),
    );
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change type'));
    await tester.pumpAndSettle();

    final novel = find.widgetWithText(ChoiceChip, 'Novel');
    await tester.ensureVisible(novel);
    await tester.tap(novel);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(novel).selected, isTrue);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await repository.findEntry(entry.id!))!.type, ContentType.novel);
  });

  testWidgets('title details can queue and mark several chapters', (
    tester,
  ) async {
    final entry = (await repository.libraryOnce()).firstWhere(
      (entry) => entry.type == ContentType.manga,
    );
    final libraryId = entry.id!;
    // The fixture's second chapter is already offline, so queueing both must
    // send only the first chapter to the download manager.
    final chapters = await repository.chaptersFor(libraryId);
    final queue = _ChapterQueue();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          downloadManagerProvider.overrideWithValue(queue),
          libraryOverviewProvider.overrideWithValue(
            AsyncData([LibraryItem(entry: entry, chapters: chapters)]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: LibraryDetailScreen(libraryId: libraryId),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> selectAll() async {
      await tester.ensureVisible(find.text('Select'));
      await tester.tap(find.text('Select'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
    }

    await selectAll();
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(queue.chapters.map((chapter) => chapter.id), [chapters.first.id]);

    await selectAll();
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();
    final finished = await repository.chaptersFor(libraryId);
    expect(finished.every((chapter) => chapter.readAt != null), isTrue);
    // The fixture's second chapter had no history; marking it read must not
    // create one. The first chapter's earlier progress stays untouched.
    expect(
      await repository.historyForChapter(libraryId, finished.last.id!),
      isNull,
    );
    expect(
      await repository.historyForChapter(libraryId, finished.first.id!),
      isNotNull,
    );

    await selectAll();
    await tester.tap(find.text('Mark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as unread'));
    await tester.pumpAndSettle();
    final reset = await repository.chaptersFor(libraryId);
    expect(reset.every((chapter) => chapter.readAt == null), isTrue);
    expect(reset.last.isDownloaded, isTrue);
    expect(
      await repository.historyForChapter(libraryId, reset.first.id!),
      isNotNull,
    );
  });

  testWidgets('title details sort newest first and remember the choice', (
    tester,
  ) async {
    final entry = (await repository.libraryOnce()).firstWhere(
      (entry) => entry.type == ContentType.manga,
    );
    final libraryId = entry.id!;
    final initial = await repository.chaptersFor(libraryId);
    await repository.setChaptersCompleted(libraryId, {
      initial.last.id!,
    }, completed: true);
    final chapters = await repository.chaptersFor(libraryId);
    final store = _MemorySettingsStore();

    Future<void> pumpDetail() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            libraryRepositoryProvider.overrideWithValue(repository),
            readerSettingsStoreProvider.overrideWithValue(store),
            libraryOverviewProvider.overrideWithValue(
              AsyncData([LibraryItem(entry: entry, chapters: chapters)]),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: LibraryDetailScreen(libraryId: libraryId),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpDetail();

    final newest = find.byKey(ValueKey('library-chapter-${chapters.last.id}'));
    final oldest = find.byKey(ValueKey('library-chapter-${chapters.first.id}'));
    expect(
      tester.getTopLeft(newest).dy,
      lessThan(tester.getTopLeft(oldest).dy),
    );

    final colors = AnimediaColors.dark();
    expect(tester.widget<ListTile>(newest).tileColor, colors.surfaceMuted);
    expect(tester.widget<ListTile>(oldest).tileColor, isNull);
    expect(find.byIcon(AppIcons.checkCircle), findsOneWidget);
    expect(find.text('Latest first'), findsOneWidget);

    await tester.tap(find.byTooltip('Sort chapters'));
    await tester.pumpAndSettle();
    expect(find.text('Oldest first'), findsOneWidget);
    expect(
      tester.getTopLeft(oldest).dy,
      lessThan(tester.getTopLeft(newest).dy),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(store.saved.chapterOrder, ChapterOrder.oldestFirst);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
    await pumpDetail();
    expect(find.text('Oldest first'), findsOneWidget);
    expect(
      tester.getTopLeft(oldest).dy,
      lessThan(tester.getTopLeft(newest).dy),
    );
  });

  testWidgets('library grid fits a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          autoCheckOnLibraryOpenProvider.overrideWithValue(false),
          showAdultContentProvider.overrideWithValue(true),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const LibraryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(find.text('Library'), findsOneWidget);
    expect(find.byType(LibraryCard), findsWidgets);

    await closeLibrary(tester);
  });

  testWidgets('library grid fits a very narrow phone with huge text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(280, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          autoCheckOnLibraryOpenProvider.overrideWithValue(false),
          showAdultContentProvider.overrideWithValue(true),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const LibraryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(LibraryCard), findsWidgets);

    await closeLibrary(tester);
  });

  testWidgets('title details fit a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 520);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final entry = (await repository.libraryOnce()).firstWhere(
      (entry) => entry.type == ContentType.manga,
    );
    final chapters = await repository.chaptersFor(entry.id!);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          libraryOverviewProvider.overrideWithValue(
            AsyncData([LibraryItem(entry: entry, chapters: chapters)]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: LibraryDetailScreen(libraryId: entry.id!),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pump();
    expect(find.text('Chapter 1'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adult titles are hidden unless the profile opts in', (
    tester,
  ) async {
    await pumpLibrary(tester, showAdult: false);
    expect(find.text('2 titles'), findsOneWidget);
    expect(find.text('Night Signal'), findsNothing);
    await closeLibrary(tester);
  });

  testWidgets('shows titles with offline, adult, and progress badges', (
    tester,
  ) async {
    await pumpLibrary(tester);

    expect(find.text('Library'), findsOneWidget);
    expect(find.text('3 titles'), findsOneWidget);
    expect(find.text('Sakura Static'), findsOneWidget);
    expect(find.text('Lantern Letters'), findsOneWidget);
    expect(find.text('Night Signal'), findsOneWidget);

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('18+'), findsOneWidget);
    expect(find.text('Reading Chapter 1 · 50%'), findsOneWidget);
    expect(find.byIcon(AppIcons.heart), findsOneWidget);

    await closeLibrary(tester);
  });

  testWidgets('shows new chapter badges after an update check', (tester) async {
    final saved = await repository.libraryOnce();
    final entry = saved.firstWhere((item) => item.title == 'Sakura Static');
    await repository.recordUpdateCheck(
      entry.id!,
      checkedAt: DateTime(2026, 6, 1),
      newChapterCount: 2,
    );

    await pumpLibrary(tester);

    expect(find.byKey(const Key('library-updates-button')), findsOneWidget);
    expect(find.text('2 new'), findsOneWidget);

    await closeLibrary(tester);
  });

  testWidgets('tabs narrow the grid by content type', (tester) async {
    await pumpLibrary(tester);

    await tester.tap(find.byKey(const Key('library-tab-manga')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Sakura Static'), findsOneWidget);
    expect(find.text('Lantern Letters'), findsNothing);
    expect(find.text('Night Signal'), findsNothing);

    await tester.tap(find.byKey(const Key('library-tab-novels')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Sakura Static'), findsNothing);
    expect(find.text('Lantern Letters'), findsOneWidget);

    await closeLibrary(tester);
  });

  testWidgets('filters can be applied and cleared', (tester) async {
    await pumpLibrary(tester);

    await tester.tap(find.byKey(const Key('library-filter-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Filter library'), findsOneWidget);
    await tester.tap(find.byKey(const Key('library-filter-downloaded')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('library-filter-apply')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Sakura Static'), findsOneWidget);
    expect(find.text('Lantern Letters'), findsNothing);
    expect(find.text('Night Signal'), findsNothing);
    expect(find.text('3 titles · 1 shown'), findsOneWidget);

    await tester.tap(find.byKey(const Key('library-clear-filters')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Sakura Static'), findsOneWidget);
    expect(find.text('Lantern Letters'), findsOneWidget);
    expect(find.text('Night Signal'), findsOneWidget);

    await closeLibrary(tester);
  });
}
