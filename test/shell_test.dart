import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/features/shell/presentation/widgets/app_sidebar.dart';
import 'package:animediabrah/features/shell/presentation/widgets/pill_bottom_nav.dart';

Future<void> bootIntoShell(WidgetTester tester) async {
  await tester.pumpWidget(const ProviderScope(child: AnimediaBrahApp()));
  await tester.pump(AppMotion.splash);
  await tester.pumpAndSettle();
}

void main() {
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
    await tester.pumpAndSettle();
    expect(find.text('Your library will live here'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-downloads')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing downloaded yet'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.text('Your profile is warming up'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('nav-home')));
    await tester.pumpAndSettle();
    expect(find.byType(PillBottomNav), findsOneWidget);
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
  });
}
