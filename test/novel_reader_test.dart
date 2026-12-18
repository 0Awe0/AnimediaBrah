import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/services/tts_service.dart';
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
import 'package:animediabrah/features/reader/presentation/novel_reader_screen.dart';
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

class _FakeTts implements TtsService {
  Completer<void>? _pending;
  String? spoken;
  bool stopped = false;

  @override
  Future<void> speak(String text) {
    spoken = text;
    _pending = Completer<void>();
    return _pending!.future;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {
    stopped = true;
    final pending = _pending;
    _pending = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
  }

  @override
  Future<void> setRate(double rate) async {}
}

class _FakeNovelService extends ChapterContentService {
  _FakeNovelService(this.text) : super(registry: ExtractorRegistry());

  final String text;

  @override
  Future<NovelContent> loadNovel(Chapter chapter) async {
    return NovelContent(text: text, title: chapter.title);
  }
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late LibraryEntry entry;
  late List<Chapter> chapters;
  late _FakeTts tts;

  final text = List.generate(
    8,
    (index) =>
        'Paragraph $index. The lanterns woke one by one, and the paper '
        'moon above the library began to glow. ${'A quiet story unfolded. ' * 8}',
  ).join('\n\n');

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
    tts = _FakeTts();

    final id = await repository.saveEntry(
      const LibraryEntry(
        title: 'The Lantern Library',
        type: ContentType.novel,
        sourceUrl: 'https://example.com/novel/lantern',
      ),
    );
    await repository.replaceChapters(id, const [
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        url: 'https://example.com/novel/lantern/1',
      ),
      ChapterDraft(
        title: 'Chapter 2',
        number: '2',
        url: 'https://example.com/novel/lantern/2',
      ),
    ]);
    entry = (await repository.findEntry(id))!;
    chapters = await repository.chaptersFor(id);
  });

  tearDown(() => db.close());

  Future<_MemorySettingsStore> pumpReader(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final store = _MemorySettingsStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          downloadsProvider.overrideWith(
            (ref) => Stream.value(const <DownloadTask>[]),
          ),
          readerSettingsStoreProvider.overrideWithValue(store),
          ttsServiceProvider.overrideWithValue(tts),
          chapterContentServiceProvider.overrideWithValue(
            _FakeNovelService(text),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: NovelReaderScreen(
            session: ReaderSession(
              entry: entry,
              chapter: chapters.first,
              chapters: chapters,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('novel reader shows text and toolbar controls', (tester) async {
    await pumpReader(tester);

    expect(find.byType(SelectableText), findsOneWidget);
    expect(find.textContaining('The lanterns woke'), findsOneWidget);
    expect(find.text('The Lantern Library'), findsOneWidget);
    expect(find.byTooltip('Read aloud'), findsOneWidget);
    expect(find.byTooltip('Theme: Soft dark'), findsOneWidget);
    expect(find.textContaining('%'), findsWidgets);
  });

  testWidgets('chapter list sorts newest first, shades read rows, and saves', (
    tester,
  ) async {
    await repository.setChaptersCompleted(entry.id!, {
      chapters.last.id!,
    }, completed: true);
    chapters = await repository.chaptersFor(entry.id!);
    final store = await pumpReader(tester);

    await tester.tap(find.byTooltip('Chapter list'));
    await tester.pumpAndSettle();

    final second = find.byKey(ValueKey('reader-chapter-${chapters.last.id}'));
    final first = find.byKey(ValueKey('reader-chapter-${chapters.first.id}'));
    expect(tester.getTopLeft(second).dy, lessThan(tester.getTopLeft(first).dy));

    final colors = AnimediaColors.dark();
    expect(tester.widget<Material>(second).color, colors.surfaceMuted);
    expect(tester.widget<Material>(first).color, colors.surfaceRaised);
    expect(find.text('Latest first'), findsOneWidget);

    await tester.tap(find.byTooltip('Sort chapters'));
    await tester.pumpAndSettle();
    expect(find.text('Oldest first'), findsOneWidget);
    expect(tester.getTopLeft(first).dy, lessThan(tester.getTopLeft(second).dy));
    await tester.pump(const Duration(milliseconds: 500));
    expect(store.saved.chapterOrder, ChapterOrder.oldestFirst);
  });

  testWidgets('theme, font size, and settings persist', (tester) async {
    final store = await pumpReader(tester);

    await tester.tap(find.byTooltip('Larger text'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(store.saved.novelFontSize, 19);

    await tester.tap(find.byTooltip('Theme: Soft dark'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Theme: Sepia'), findsOneWidget);

    await tester.tap(find.byTooltip('Reader settings'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Novel reading'), findsOneWidget);
    await tester.tap(find.text('Pages'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(PageView), findsOneWidget);
  });

  testWidgets('text to speech starts and stops', (tester) async {
    await pumpReader(tester);

    await tester.tap(find.byTooltip('Read aloud'));
    await tester.pump();
    expect(tts.spoken, contains('The lanterns woke'));
    expect(find.byTooltip('Stop reading aloud'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop reading aloud'));
    await tester.pumpAndSettle();
    expect(tts.stopped, isTrue);
    expect(find.byTooltip('Read aloud'), findsOneWidget);
  });

  testWidgets('bookmarks toggle at the current spot', (tester) async {
    await pumpReader(tester);

    await tester.tap(find.byTooltip('Bookmark this spot'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byTooltip('Remove bookmark'), findsOneWidget);
    final saved = await repository.bookmarksFor(entry.id!);
    expect(saved, hasLength(1));
    expect(saved.single.preview, isNotEmpty);

    await tester.tap(find.byTooltip('Remove bookmark'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(await repository.bookmarksFor(entry.id!), isEmpty);
  });

  testWidgets('scrolling saves reading progress', (tester) async {
    await pumpReader(tester);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -500),
    );
    await tester.pump(const Duration(seconds: 1));

    final history = await repository.latestHistoryFor(entry.id!);
    expect(history, isNotNull);
    expect(history!.chapterId, chapters.first.id);
    expect(history.progress, greaterThan(0));
  });
}
