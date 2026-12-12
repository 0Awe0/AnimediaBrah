import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/features/search/presentation/search_screen.dart';

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late int mangaId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);

    mangaId = await repository.saveEntry(
      const LibraryEntry(
        title: 'Sakura Static',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/sakura',
        author: 'Mina Hoshino',
        category: 'Romance',
        tags: ['school'],
      ),
    );
    await repository.replaceChapters(mangaId, const [
      ChapterDraft(title: 'Chapter 1: First Signal', number: '1'),
      ChapterDraft(title: 'Chapter 2: Static', number: '2'),
    ]);
    await repository.saveEntry(
      const LibraryEntry(
        title: 'Lantern Letters',
        type: ContentType.novel,
        sourceUrl: 'https://example.com/lantern',
        author: 'Mika Aoki',
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpSearch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [libraryRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(theme: AppTheme.dark(), home: const SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tearDownWidget(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('searches titles and shows a card', (tester) async {
    await pumpSearch(tester);

    expect(find.text('Search your library'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('global-search-field')),
      'sakura',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(Key('search-title-$mangaId')), findsOneWidget);
    expect(find.text('Sakura Static'), findsWidgets);
    expect(find.text('Lantern Letters'), findsNothing);

    await tearDownWidget(tester);
  });

  testWidgets('finds chapters and clears the query', (tester) async {
    await pumpSearch(tester);

    await tester.enterText(
      find.byKey(const Key('global-search-field')),
      'static',
    );
    await tester.pumpAndSettle();

    expect(find.text('Chapters'), findsOneWidget);
    expect(find.text('Chapter 2: Static'), findsOneWidget);

    await tester.tap(find.byKey(const Key('global-search-clear')));
    await tester.pumpAndSettle();

    expect(find.text('Search your library'), findsOneWidget);

    await tearDownWidget(tester);
  });

  testWidgets('shows a friendly empty state for no matches', (tester) async {
    await pumpSearch(tester);

    await tester.enterText(
      find.byKey(const Key('global-search-field')),
      'starlight',
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Nothing matched'), findsOneWidget);

    await tearDownWidget(tester);
  });

  testWidgets('an unsaved title can be searched on an added source', (
    tester,
  ) async {
    await pumpSearch(tester);
    await tester.enterText(
      find.byKey(const Key('global-search-field')),
      'something new',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search added sources online'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a source'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'example.com'), findsOneWidget);
    await tearDownWidget(tester);
  });
}
