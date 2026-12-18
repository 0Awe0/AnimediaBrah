import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/features/profile/presentation/about_screen.dart';
import 'package:animediabrah/features/profile/presentation/privacy_screen.dart';

void main() {
  testWidgets('privacy screen explains local data and PIN limits', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PrivacyScreen()),
    );
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('Your data stays on your device'), findsOneWidget);
    expect(find.textContaining('does not encrypt'), findsOneWidget);
  });

  testWidgets('about screen links to privacy and licenses', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AboutScreen()),
    );
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('Open-source licenses'), findsOneWidget);
  });

  testWidgets('first-run legal links open outside the app router', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: AboutScreen(onAccept: () {})),
    );

    await tester.tap(find.text('Privacy'));
    await tester.pumpAndSettle();
    expect(find.text('Your data stays on your device'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open-source licenses'));
    await tester.pumpAndSettle();
    expect(find.text('Licenses'), findsOneWidget);
  });
}
