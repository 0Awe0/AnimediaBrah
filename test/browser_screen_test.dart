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

  Future<void> pumpBrowser(
    WidgetTester tester,
    Uri url, {
    required Future<bool> Function(Uri) launch,
    Size size = const Size(420, 820),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          openBraveProvider.overrideWithValue(launch),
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

  testWidgets('importing a shared link does not launch the browser', (
    tester,
  ) async {
    await pumpBrowser(
      tester,
      Uri.parse('https://example.com/manga/lantern'),
      launch: (_) async =>
          fail('Shared links must not launch Brave automatically'),
    );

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

  testWidgets('only tapping Open in Brave launches the browser', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final uri = Uri.parse('https://example.com/story/${'long-title-' * 40}');
    final opened = <Uri>[];
    await pumpBrowser(
      tester,
      uri,
      size: const Size(320, 560),
      launch: (target) async {
        opened.add(target);
        return false;
      },
    );
    expect(opened, isEmpty);
    expect(find.text('Link options'), findsOneWidget);
    expect(find.text('Open in Brave').hitTestable(), findsOneWidget);
    expect(find.text('Add this link to library').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Open in Brave'));
    await tester.pumpAndSettle();
    expect(opened, [uri]);
    expect(find.textContaining('Could not open Brave'), findsOneWidget);
  });
}
