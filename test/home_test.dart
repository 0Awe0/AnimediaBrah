import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/features/browser/presentation/browser_screen.dart';

Future<void> bootToHome(WidgetTester tester) async {
  await tester.pumpWidget(const ProviderScope(child: AnimediaBrahApp()));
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

  testWidgets('valid links open the in-app browser', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await bootToHome(tester);

    await tester.enterText(find.byType(TextField).first, 'example.com/story');
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsOneWidget);
    expect(find.text("This build can't show web pages inline"), findsOneWidget);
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

  testWidgets('home fits a small phone without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await bootToHome(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Paste a link'), findsOneWidget);
    expect(find.text('The Lantern Library'), findsOneWidget);
  });
}
