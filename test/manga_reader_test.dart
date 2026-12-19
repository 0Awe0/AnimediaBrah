import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/storage/reader_settings_store.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/chapter_content.dart';
import 'package:animediabrah/domain/entities/download_task.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/chapter_content_service.dart';
import 'package:animediabrah/features/downloads/presentation/download_providers.dart';
import 'package:animediabrah/features/reader/presentation/manga_reader_screen.dart';
import 'package:animediabrah/features/reader/presentation/reader_providers.dart';
import 'package:animediabrah/features/reader/presentation/reader_settings.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _MemorySettingsStore extends ReaderSettingsStore {
  ReaderSettings saved = const ReaderSettings();

  @override
  Future<ReaderSettings> load() async => saved;

  @override
  Future<void> save(ReaderSettings settings) async {
    saved = settings;
  }
}

class _FakeContentService extends ChapterContentService {
  _FakeContentService(this.content) : super(registry: ExtractorRegistry());

  final MangaContent content;

  @override
  Future<MangaContent> loadManga(Chapter chapter) async => content;
}

class _FailingContentService extends ChapterContentService {
  _FailingContentService() : super(registry: ExtractorRegistry());

  @override
  Future<MangaContent> loadManga(Chapter chapter) async {
    throw const ChapterContentException('The site is taking a nap.');
  }
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late LibraryEntry entry;
  late List<Chapter> chapters;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);

    final id = await repository.saveEntry(
      const LibraryEntry(
        title: 'The Lantern Library',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/manga/lantern',
      ),
    );
    await repository.replaceChapters(id, const [
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        url: 'https://example.com/manga/lantern/1',
      ),
      ChapterDraft(
        title: 'Chapter 2',
        number: '2',
        url: 'https://example.com/manga/lantern/2',
      ),
      ChapterDraft(
        title: 'Chapter 3',
        number: '3',
        url: 'https://example.com/manga/lantern/3',
      ),
    ]);
    entry = (await repository.findEntry(id))!;
    chapters = await repository.chaptersFor(id);
  });

  tearDown(() => db.close());

  MangaContent content() {
    return MangaContent(
      pages: [
        for (var index = 1; index <= 4; index++)
          Uri.parse('https://example.com/pages/$index.jpg'),
      ],
      title: 'Chapter 1',
    );
  }

  Future<void> pumpReader(
    WidgetTester tester, {
    ChapterContentService? service,
    double? pageHeight,
    MangaPageBuilder? pageBuilder,
    _MemorySettingsStore? store,
  }) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final session = ReaderSession(
      entry: entry,
      chapter: chapters.first,
      chapters: chapters,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          downloadsProvider.overrideWith(
            (ref) => Stream.value(const <DownloadTask>[]),
          ),
          readerSettingsStoreProvider.overrideWithValue(
            store ?? _MemorySettingsStore(),
          ),
          chapterContentServiceProvider.overrideWithValue(
            service ?? _FakeContentService(content()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: MangaReaderScreen(
            session: session,
            pageBuilder:
                pageBuilder ??
                (context, url, fit) => SizedBox(
                  height: pageHeight,
                  child: ColoredBox(
                    color: const Color(0xFF2A2040),
                    child: Center(
                      child: Text(url.path, textAlign: TextAlign.center),
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('manga reader cycles webtoon, single, and double spreads', (
    tester,
  ) async {
    await pumpReader(tester);

    expect(find.text('/pages/1.jpg'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);

    await tester.tap(find.byTooltip('Change layout (Webtoon)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Change layout (Single page)'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);

    await tester.tap(find.byTooltip('Change layout (Single page)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Change layout (Double page)'), findsOneWidget);
    expect(find.text('1–2 / 4'), findsOneWidget);
    expect(find.text('/pages/2.jpg'), findsOneWidget);
  });

  testWidgets('wheel scrolling back up does not zoom or lock the reader', (
    tester,
  ) async {
    await pumpReader(tester, pageHeight: 800);
    final list = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
    final position = list.controller!.position;
    for (final delta in [650.0, -250.0, -200.0]) {
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: const Offset(200, 400),
          scrollDelta: Offset(0, delta),
        ),
      );
      await tester.pump();
    }
    expect(position.pixels, closeTo(200, 0.1));
    expect(
      tester.getTopLeft(find.text('/pages/1.jpg')).dy,
      inInclusiveRange(170, 200),
    );
    await tester.pump(const Duration(seconds: 1));
  });

  Future<ValueNotifier<double>> pumpResizingPages(WidgetTester tester) async {
    final height = ValueNotifier(600.0);
    addTearDown(height.dispose);
    await pumpReader(
      tester,
      pageBuilder: (_, url, _) => ValueListenableBuilder(
        valueListenable: height,
        builder: (_, value, _) => SizedBox(
          height: url.path == '/pages/1.jpg' ? value : 600,
          child: Center(child: Text(url.path)),
        ),
      ),
    );
    return height;
  }

  testWidgets('late image sizes above the viewport keep the page anchored', (
    tester,
  ) async {
    final height = await pumpResizingPages(tester);
    final list = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
    list.controller!.jumpTo(750);
    await tester.pump();
    final page = find.text('/pages/2.jpg');
    final before = tester.getCenter(page);
    for (final size in [1100.0, 450.0]) {
      height.value = size;
      await tester.pump();
      expect(tester.getCenter(page), before);
    }
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a touch fling keeps moving when a previous page loads', (
    tester,
  ) async {
    final height = await pumpResizingPages(tester);
    final list = tester.widget<CustomScrollView>(find.byType(CustomScrollView));
    list.controller!.jumpTo(650);
    await tester.pump();
    await tester.flingFrom(const Offset(210, 500), const Offset(0, -150), 1200);
    await tester.pump();
    final page = find.text('/pages/2.jpg');
    final before = tester.getCenter(page).dy;
    height.value = 950;
    await tester.pump(const Duration(milliseconds: 16));
    final after = tester.getCenter(page).dy;
    expect(after, inInclusiveRange(before - 40, before));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getCenter(page).dy, lessThan(after));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('turning a page saves progress', (tester) async {
    await pumpReader(tester);

    await tester.tap(find.byTooltip('Change layout (Webtoon)'));
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byType(PageView));
    await tester.tapAt(Offset(rect.right - 10, rect.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('2 / 4'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    final history = await repository.latestHistoryFor(entry.id!);
    expect(history, isNotNull);
    expect(history!.progress, closeTo(0.5, 0.01));
  });

  testWidgets('chapter list switches chapters', (tester) async {
    await pumpReader(tester);

    await tester.tap(find.byTooltip('Chapter list').first);
    await tester.pumpAndSettle();

    expect(find.text('Chapter 2'), findsWidgets);
    expect(find.text('3 chapters'), findsOneWidget);
  });

  testWidgets('chapter list sorts newest first, shades read rows, and saves', (
    tester,
  ) async {
    final store = _MemorySettingsStore();
    await repository.setChaptersCompleted(entry.id!, {
      chapters[1].id!,
    }, completed: true);
    chapters = await repository.chaptersFor(entry.id!);
    await pumpReader(tester, store: store);

    await tester.tap(find.byTooltip('Chapter list').first);
    await tester.pumpAndSettle();

    final third = find.byKey(ValueKey('reader-chapter-${chapters[2].id}'));
    final second = find.byKey(ValueKey('reader-chapter-${chapters[1].id}'));
    final first = find.byKey(ValueKey('reader-chapter-${chapters[0].id}'));
    expect(tester.getTopLeft(third).dy, lessThan(tester.getTopLeft(second).dy));
    expect(tester.getTopLeft(second).dy, lessThan(tester.getTopLeft(first).dy));

    final colors = AnimediaColors.dark();
    expect(tester.widget<Material>(third).color, colors.surface);
    expect(tester.widget<Material>(second).color, colors.surfaceMuted);
    expect(tester.widget<Material>(first).color, colors.surfaceRaised);
    expect(find.text('Latest first'), findsOneWidget);

    await tester.tap(find.byTooltip('Sort chapters'));
    await tester.pumpAndSettle();
    expect(find.text('Oldest first'), findsOneWidget);
    expect(tester.getTopLeft(first).dy, lessThan(tester.getTopLeft(second).dy));
    expect(tester.getTopLeft(second).dy, lessThan(tester.getTopLeft(third).dy));
    await tester.pump(const Duration(milliseconds: 500));
    expect(store.saved.chapterOrder, ChapterOrder.oldestFirst);
  });

  testWidgets('reader settings sheet changes the layout and persists', (
    tester,
  ) async {
    final store = _MemorySettingsStore();
    await pumpReader(tester, store: store);

    await tester.tap(find.byTooltip('Reader settings'));
    await tester.pumpAndSettle();

    expect(find.text('Reader settings'), findsOneWidget);
    expect(find.text('Night pages'), findsOneWidget);

    await tester.tap(find.text('Double page'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Change layout (Double page)'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(store.saved.mangaLayout, MangaLayout.double);
  });

  testWidgets('a loading failure shows a friendly retreat', (tester) async {
    await pumpReader(tester, service: _FailingContentService());

    expect(find.text("Couldn't open that chapter"), findsOneWidget);
    expect(find.text('The site is taking a nap.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Go back'), findsOneWidget);
  });
}
