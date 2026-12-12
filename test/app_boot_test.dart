// Smoke tests for the app bootstrap, splash, and landing canvas.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/core/constants/app_info.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/core/widgets/app_logo.dart';
import 'package:animediabrah/features/home/presentation/home_preview.dart';

const _emptyFeed = AsyncData(HomeFeed());

void main() {
  testWidgets('app shows the splash then the landing canvas', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [homeFeedProvider.overrideWithValue(_emptyFeed)],
        child: const AnimediaBrahApp(),
      ),
    );

    expect(find.text(AppInfo.tagline), findsOneWidget);
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);

    await tester.pump(AppMotion.splash);
    await tester.pumpAndSettle();

    expect(find.text(AppInfo.tagline), findsNothing);
    expect(find.text(AppInfo.name), findsOneWidget);
  });

  testWidgets('splash respects reduce motion', (tester) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(
          disableAnimations: true,
          reduceMotion: true,
        );
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [homeFeedProvider.overrideWithValue(_emptyFeed)],
        child: const AnimediaBrahApp(),
      ),
    );

    await tester.pump();
    expect(find.byType(AppLogo), findsOneWidget);

    await tester.pump(AppMotion.splash);
    await tester.pump();
    expect(find.text(AppInfo.tagline), findsNothing);
  });
}
