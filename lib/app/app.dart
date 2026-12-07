import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_info.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_controller.dart';
import '../features/home/presentation/home_screen.dart';

/// Root widget. Theme, routing, and shell wiring grow here in later phases.
class AnimediaBrahApp extends ConsumerWidget {
  const AnimediaBrahApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(themePreferencesProvider);

    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(accent: preferences.accent),
      darkTheme: AppTheme.dark(
        accent: preferences.accent,
        amoled: preferences.mode == AppThemeMode.amoled,
      ),
      themeMode: themeModeFor(preferences.mode),
      themeAnimationDuration: AppMotion.standard,
      themeAnimationCurve: AppMotion.softCurve,
      home: const HomeScreen(),
    );
  }
}
