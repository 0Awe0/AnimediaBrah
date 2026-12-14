import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/features/browser/presentation/browser_providers.dart';
import 'package:animediabrah/features/browser/presentation/browser_screen.dart';
import 'package:animediabrah/features/home/presentation/home_preview.dart';
import 'package:animediabrah/features/home/presentation/widgets/cover_art.dart';

Future<void> bootToHome(WidgetTester tester, {List<Uri>? openedLinks}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        openBraveProvider.overrideWithValue((uri) async {
          openedLinks?.add(uri);
          return true;
        }),
        homeFeedProvider.overrideWithValue(const AsyncData(HomeFeed.preview)),
      ],
      child: const AnimediaBrahApp(),
    ),
  );
  await tester.pump(AppMotion.splash);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home shows the link bar, hero, and shelves', (tester) async {
    tester.view.physicalSize = const Size(400, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await bootToHome(tester);

    expect(find.text('Paste a link'), findsOneWidget);
    expect(find.text('Go'), findsOneWidget);
    expect(find.text('The Lantern Library'), findsOneWidget);
    expect(find.text('Episode 12'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('New chapters'), findsOneWidget);
    expect(find.text('Downloaded'), findsOneWidget);
    expect(find.text('Sakura Static'), findsOneWidget);
  });

  testWidgets('invalid links get the friendly error', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await bootToHome(tester);

    await tester.enterText(find.byType(TextField).first, 'not a link');
    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(
      find.text("Couldn't open that link. Check it and try again."),
      findsOneWidget,
    );
  });

  testWidgets('pasted links wait for a choice before opening Brave', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final openedLinks = <Uri>[];
    await bootToHome(tester, openedLinks: openedLinks);

    await tester.enterText(find.byType(TextField).first, 'example.com/story');
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsOneWidget);
    expect(find.text('Open in Brave'), findsOneWidget);
    expect(find.text('Add this link to library'), findsOneWidget);
    expect(openedLinks, isEmpty);

    await tester.tap(find.text('Open in Brave'));
    await tester.pumpAndSettle();
    expect(openedLinks, [Uri.parse('https://example.com/story')]);
  });

  testWidgets('clipboard links are offered without launching Brave', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return {'text': 'Read this: https://example.com/from-clipboard!'};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final openedLinks = <Uri>[];
    await bootToHome(tester, openedLinks: openedLinks);

    expect(find.text('Link on your clipboard'), findsOneWidget);
    expect(find.text('example.com/from-clipboard'), findsOneWidget);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsOneWidget);
    expect(find.text('https://example.com/from-clipboard'), findsWidgets);
    expect(find.text('Add this link to library'), findsOneWidget);
    expect(openedLinks, isEmpty);
  });

  testWidgets('preview covers explain themselves', (tester) async {
    tester.view.physicalSize = const Size(400, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await bootToHome(tester);

    await tester.tap(find.text('Sakura Static'));
    await tester.pump();

    expect(
      find.text('This is a preview. Paste a link to start reading.'),
      findsOneWidget,
    );
  });

  testWidgets('home fits a small phone with larger text', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await bootToHome(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Paste a link'), findsOneWidget);
    expect(find.text('The Lantern Library'), findsOneWidget);
  });

  testWidgets('home artwork prefers chapter thumbnails and falls back', (
    tester,
  ) async {
    Future<void> pumpArt(HomeItem item) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Center(child: CoverArt(item: item)),
      ),
    );
    const base = HomeItem(
      title: 'Sakura Static',
      type: HomeContentType.manga,
      chapter: 'Chapter 3',
      colors: [Color(0xFFFF9CCB), Color(0xFFB8A6FF)],
      coverUrl: 'https://example.com/sakura/cover.jpg',
      thumbnailUrl: 'https://example.com/sakura/chapter-3.jpg',
    );

    await pumpArt(base);
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      const NetworkImage('https://example.com/sakura/chapter-3.jpg'),
    );

    await pumpArt(
      const HomeItem(
        title: 'Sakura Static',
        type: HomeContentType.manga,
        chapter: 'Chapter 3',
        colors: [Color(0xFFFF9CCB), Color(0xFFB8A6FF)],
        coverUrl: 'https://example.com/sakura/cover.jpg',
      ),
    );
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      const NetworkImage('https://example.com/sakura/cover.jpg'),
    );

    await pumpArt(
      const HomeItem(
        title: 'Sakura Static',
        type: HomeContentType.manga,
        chapter: 'Chapter 3',
        colors: [Color(0xFFFF9CCB), Color(0xFFB8A6FF)],
      ),
    );
    expect(find.byType(Image), findsNothing);
  });
}
