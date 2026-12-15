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
}
