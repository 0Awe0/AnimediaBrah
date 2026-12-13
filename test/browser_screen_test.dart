import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/services/content_type_detector.dart';
import 'package:animediabrah/domain/services/link_import_service.dart';
import 'package:animediabrah/features/browser/presentation/browser_providers.dart';
import 'package:animediabrah/features/browser/presentation/browser_screen.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FixedExtractor implements ContentExtractor {
  @override
  String get id => 'test-site';

  @override
  String get displayName => 'Test site';

  @override
  String get description => 'Canned page.';

  @override
  bool canHandle(Uri uri) => true;

  @override
  Future<ExtractedPage> extract(Uri uri) async {
    return ExtractedPage(
      url: uri,
      title: 'The Lantern Library',
      extractorId: id,
      siteName: 'Example Stories',
      kindHint: ExtractedKind.manga,
      chapters: [
        ExtractedChapter(
          title: 'Chapter 1',
          number: '1',
          url: uri.replace(path: '${uri.path}/1'),
        ),
        ExtractedChapter(
          title: 'Chapter 2',
          number: '2',
          url: uri.replace(path: '${uri.path}/2'),
        ),
      ],
    );
  }
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late LinkImportService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
    service = LinkImportService(
      registry: ExtractorRegistry(fallback: _FixedExtractor()),
      detector: const ContentTypeDetector(),
      repository: repository,
    );
  });

  tearDown(() => db.close());

  Future<void> pumpBrowser(WidgetTester tester, Uri url) async {
    tester.view.physicalSize = const Size(420, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          webViewAvailableProvider.overrideWithValue(false),
          linkImportServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: BrowserScreen(initialUrl: url),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('browser explains the fallback and still imports the link', (
    tester,
  ) async {
    await pumpBrowser(tester, Uri.parse('https://example.com/manga/lantern'));

    expect(find.text("This build can't show web pages inline"), findsOneWidget);
    expect(find.text('https://example.com/manga/lantern'), findsWidgets);

    await tester.tap(find.text('Add this link to library'));
    await tester.pumpAndSettle();

    expect(find.text('The Lantern Library'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-type-manga')), findsOneWidget);
    expect(find.textContaining('2 chapters'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to library'));
    await tester.pumpAndSettle();

    expect(
      find.text('Added "The Lantern Library" to your library'),
      findsOneWidget,
    );
    final library = await repository.libraryOnce();
    expect(library, hasLength(1));
    expect(await repository.chaptersFor(library.single.id!), hasLength(2));
  });

  testWidgets('invalid initial links show a friendly dead end', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: AppTheme.dark(), home: const BrowserScreen()),
      ),
    );

    expect(find.text("That link doesn't look right"), findsOneWidget);
    expect(find.text('Go back'), findsOneWidget);
  });

  testWidgets('typing a bad address keeps the browser open', (tester) async {
    await pumpBrowser(tester, Uri.parse('https://example.com/story'));

    await tester.enterText(find.byType(TextField), 'not a link');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();

    expect(
      find.text("That doesn't look like a web link. Try an https address."),
      findsOneWidget,
    );
    expect(find.text("This build can't show web pages inline"), findsOneWidget);
  });
}
