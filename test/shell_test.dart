import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/features/search/presentation/search_screen.dart';
import 'package:animediabrah/features/shell/presentation/widgets/app_sidebar.dart';
import 'package:animediabrah/features/shell/presentation/widgets/pill_bottom_nav.dart';

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
  });

  tearDown(() => db.close());

  Future<void> bootIntoShell(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          libraryRepositoryProvider.overrideWithValue(repository),
        ],
        child: const AnimediaBrahApp(),
      ),
    );
    await tester.pump(AppMotion.splash);
    await tester.pumpAndSettle();
  }

  /// Unmounts the app so Drift's stream cleanup timers can run.
  Future<void> closeShell(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('phone layout uses the floating pill nav', (tester) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await bootIntoShell(tester);

    expect(find.byType(PillBottomNav), findsOneWidget);
    expect(find.byType(AppSidebar), findsNothing);
    expect(tester.getSize(find.byType(PillBottomNav)).height, lessThan(120));
    expect(find.text('AnimediaBrah'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-library')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Your library is cozy and quiet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-downloads')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing downloaded yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.text('Your profile is warming up'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-home')));
    await tester.pumpAndSettle();
    expect(find.byType(PillBottomNav), findsOneWidget);

    await closeShell(tester);
  });

  testWidgets('wide layout uses the labelled sidebar', (tester) async {
    tester.view.physicalSize = const Size(1200, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await bootIntoShell(tester);

    expect(find.byType(AppSidebar), findsOneWidget);
    expect(find.byType(PillBottomNav), findsNothing);

    await tester.tap(find.byKey(const ValueKey('nav-downloads')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing downloaded yet'), findsOneWidget);

    await closeShell(tester);
  });

  testWidgets(
    'Windows shortcuts open search and navigation adapts after resizing',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await bootIntoShell(tester);
      expect(find.byType(AppSidebar), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsNothing);

      tester.view.physicalSize = const Size(400, 820);
      await tester.pumpAndSettle();
      expect(find.byType(PillBottomNav), findsOneWidget);
      await closeShell(tester);
    },
    variant: const TargetPlatformVariant({TargetPlatform.windows}),
  );
}
