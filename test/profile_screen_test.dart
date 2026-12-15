import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/core/storage/profile_store.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/features/profile/presentation/profile_gate.dart';
import 'package:animediabrah/features/profile/presentation/profile_screen.dart';

void main() {
  testWidgets('renames the active profile from the profile screen', (
    tester,
  ) async {
    String? renamedTo;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileActionsProvider.overrideWithValue((
            profile: LocalProfile.main,
            switchProfile: () {},
            changePin: (_) async {},
            rename: (name) async => renamedTo = name,
          )),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profile-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('profile-rename-field')),
      'Weekend reads',
    );
    await tester.tap(find.byKey(const Key('profile-rename-save')));
    await tester.pumpAndSettle();

    expect(renamedTo, 'Weekend reads');
    expect(find.text('Profile renamed.'), findsOneWidget);
  });
}
