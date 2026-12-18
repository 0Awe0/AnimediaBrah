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
import 'package:animediabrah/features/history/presentation/history_screen.dart';

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late int libraryId;
  late List<Chapter> chapters;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);

    libraryId = await repository.saveEntry(
      const LibraryEntry(
        title: 'Sakura Static',
        type: ContentType.manga,
        sourceUrl: 'https://example.com/sakura',
        coverUrl: 'https://example.com/sakura/cover.jpg',
      ),
    );
    await repository.replaceChapters(libraryId, const [
      ChapterDraft(
        title: 'Chapter 1',
        number: '1',
        thumbnailUrl: 'https://example.com/sakura/chapter-1.jpg',
      ),
      ChapterDraft(title: 'Chapter 2', number: '2'),
    ]);
    chapters = await repository.chaptersFor(libraryId);
    await repository.saveProgress(
      libraryId: libraryId,
      chapterId: chapters.first.id!,
      progress: 0.35,
    );
    await repository.saveProgress(
      libraryId: libraryId,
      chapterId: chapters.last.id!,
      progress: 1,
      completed: true,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> pumpHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [libraryRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(theme: AppTheme.dark(), home: const HistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tearDownWidget(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('lists recent chapters with progress', (tester) async {
    await pumpHistory(tester);

    expect(
      find.byKey(ValueKey('history-row-$libraryId-${chapters.first.id}')),
      findsOneWidget,
    );
    expect(find.text('Finished'), findsOneWidget);
    expect(find.text('35%'), findsOneWidget);
    expect(
      tester.widgetList<Image>(find.byType(Image)).map((image) => image.image),
      contains(const NetworkImage('https://example.com/sakura/chapter-1.jpg')),
    );
    expect(
      tester.widgetList<Image>(find.byType(Image)).map((image) => image.image),
      contains(const NetworkImage('https://example.com/sakura/cover.jpg')),
    );

    await tearDownWidget(tester);
  });

  testWidgets('removes a single chapter from history', (tester) async {
    await pumpHistory(tester);

    await tester.tap(
      find.byKey(ValueKey('history-remove-$libraryId-${chapters.first.id}')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(ValueKey('history-row-$libraryId-${chapters.first.id}')),
      findsNothing,
    );
    expect(await repository.latestHistoryFor(libraryId), isNotNull);

    await tearDownWidget(tester);
  });

  testWidgets('clears all history after confirmation', (tester) async {
    await pumpHistory(tester);

    await tester.tap(find.byKey(const Key('history-clear-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('history-clear-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('No history yet'), findsOneWidget);

    await tearDownWidget(tester);
    expect(await repository.latestHistoryFor(libraryId), isNull);
    final chaptersAfterClear = await repository.chaptersFor(libraryId);
    expect(chaptersAfterClear.last.readAt, isNotNull);
  });
}
