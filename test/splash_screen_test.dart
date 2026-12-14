import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/core/constants/app_info.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/core/widgets/app_logo.dart';
import 'package:animediabrah/features/splash/presentation/splash_screen.dart';

void main() {
  testWidgets('splash keeps the logo, name, and tagline centered', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 520);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark(), home: const SplashScreen()),
    );
    await tester.pumpAndSettle();

    final center = tester.getCenter(find.byType(Scaffold)).dx;
    expect(tester.getCenter(find.byType(AppLogo)).dx, closeTo(center, 1));
    expect(tester.getCenter(find.text(AppInfo.name)).dx, closeTo(center, 1));
    expect(tester.getCenter(find.text(AppInfo.tagline)).dx, closeTo(center, 1));
    expect(tester.takeException(), isNull);
  });
}
