import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/services/content_type_detector.dart';
import 'package:animediabrah/domain/services/link_import_service.dart';
import 'package:animediabrah/features/browser/presentation/widgets/import_preview_sheet.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FixedExtractor implements ContentExtractor {
  _FixedExtractor(this.page);

  final ExtractedPage page;

  @override
  String get id => 'test-site';

  @override
  String get displayName => 'Test site';

  @override
  String get description => 'Canned page.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async => page;
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
  });

  tearDown(() => db.close());

  ExtractedPage seriesPage({
    String title = 'The Lantern Library',
    List<ExtractedChapter> chapters = const [],
  }) {
    return ExtractedPage(
      url: Uri.parse('https://example.com/manga/lantern'),
      title: title,
      extractorId: 'test-site',
      siteName: 'Example Stories',
      kindHint: ExtractedKind.manga,
      imageUrls: const [
        'https://example.com/pages/1.jpg',
        'https://example.com/pages/2.jpg',
        'https://example.com/pages/3.jpg',
      ],
      textContent: 'A quiet chapter under the lanterns. ' * 20,
      chapters: chapters,
    );
  }

  Future<void> pumpSheet(WidgetTester tester, LinkImportService service) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [linkImportServiceProvider.overrideWithValue(service)],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showModalBottomSheet<LinkImportResult>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (context) => ImportPreviewSheet(
                      url: Uri.parse('https://example.com/manga/lantern'),
                    ),
                  ),
                  child: const Text('Open preview'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open preview'));
    await tester.pumpAndSettle();
  }

  testWidgets('type and page mode can be corrected before saving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    const title =
        'The Lantern Library and the Adventures of Its Extraordinary Readers';
    final page = seriesPage(
      title: title,
      chapters: [
        ExtractedChapter(
          title: 'Chapter 1',
          number: '1',
          url: Uri.parse('https://example.com/manga/lantern/1'),
        ),
        ExtractedChapter(
          title: 'Chapter 2',
          number: '2',
          url: Uri.parse('https://example.com/manga/lantern/2'),
        ),
      ],
    );
    final service = LinkImportService(
      registry: ExtractorRegistry(fallback: _FixedExtractor(page)),
      detector: const ContentTypeDetector(),
      repository: repository,
    );

    await pumpSheet(tester, service);

    expect(find.text(title), findsOneWidget);
    expect(tester.widget<Text>(find.text(title)).maxLines, isNull);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('import-type-manga')), findsOneWidget);
    expect(find.textContaining('2 chapters'), findsOneWidget);

    final novelChip = find.byKey(const ValueKey('import-type-novel'));
    await tester.ensureVisible(novelChip);
    await tester.tap(novelChip);
    await tester.pumpAndSettle();
    final singleChapterChip = find.byKey(
      const ValueKey('import-mode-singleChapter'),
    );
    await tester.ensureVisible(singleChapterChip);
    await tester.tap(singleChapterChip);
    await tester.pumpAndSettle();

    expect(find.textContaining('1 chapter'), findsOneWidget);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Add to library'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add to library'));
    await tester.pumpAndSettle();

    final library = await repository.libraryOnce();
    expect(library.single.type, ContentType.novel);
    expect(await repository.chaptersFor(library.single.id!), hasLength(1));
  });

  testWidgets('a series page without chapters cannot be saved', (tester) async {
    final service = LinkImportService(
      registry: ExtractorRegistry(fallback: _FixedExtractor(seriesPage())),
      detector: const ContentTypeDetector(),
      repository: repository,
    );

    await pumpSheet(tester, service);

    expect(find.text('Nothing to add'), findsOneWidget);
    expect(find.textContaining('No chapter list was found'), findsOneWidget);

    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Nothing to add'),
    );
    expect(button.onPressed, isNull);
  });
}
