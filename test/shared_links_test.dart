import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/platform/shared_link_service.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/features/browser/presentation/browser_screen.dart';
import 'package:animediabrah/features/home/presentation/home_preview.dart';

class _FakeSharedLinks extends SharedLinkService {
  _FakeSharedLinks({this.initial, Stream<Uri>? links})
    : _links = links ?? Stream<Uri>.empty(),
      super(supported: false);

  final Uri? initial;
  final Stream<Uri> _links;

  @override
  bool get isSupported => true;

  @override
  Future<Uri?> initialLink() async => initial;

  @override
  Stream<Uri> links() => _links;
}

void main() {
  testWidgets('a share that launches the app opens the browser', (
    tester,
  ) async {
    final service = _FakeSharedLinks(
      initial: Uri.parse('https://example.com/shared-story'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedLinkServiceProvider.overrideWithValue(service),
          homeFeedProvider.overrideWithValue(const AsyncData(HomeFeed.preview)),
        ],
        child: const AnimediaBrahApp(),
      ),
    );
    await tester.pump(AppMotion.splash);
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsOneWidget);
    expect(find.text('https://example.com/shared-story'), findsWidgets);
  });

  testWidgets('a share while running opens the browser', (tester) async {
    final controller = StreamController<Uri>.broadcast();
    addTearDown(controller.close);
    final service = _FakeSharedLinks(links: controller.stream);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedLinkServiceProvider.overrideWithValue(service),
          homeFeedProvider.overrideWithValue(const AsyncData(HomeFeed.preview)),
        ],
        child: const AnimediaBrahApp(),
      ),
    );
    await tester.pump(AppMotion.splash);
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsNothing);
    expect(find.text('Sakura Static'), findsOneWidget);

    controller.add(Uri.parse('https://example.com/from-another-app'));
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsOneWidget);
    expect(find.text('https://example.com/from-another-app'), findsWidgets);
  });
}
