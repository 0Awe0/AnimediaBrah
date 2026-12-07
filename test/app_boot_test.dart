// Smoke test for the app bootstrap and landing canvas.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/core/constants/app_info.dart';

void main() {
  testWidgets('app boots and shows the wordmark', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: AnimediaBrahApp()),
    );

    expect(find.text(AppInfo.name), findsOneWidget);
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
