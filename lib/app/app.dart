import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_info.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/theme_controller.dart';
import '../features/shell/presentation/widgets/windows_shortcuts.dart';
import 'notification_route_listener.dart';
import 'router.dart';
import 'shared_link_listener.dart';

/// Root widget. Theme and routing grow here in later phases.
class AnimediaBrahApp extends ConsumerWidget {
  const AnimediaBrahApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(themePreferencesProvider);
    final router = ref.watch(routerProvider);
    final accessibility = View.of(context)
        .platformDispatcher
        .accessibilityFeatures;
    final reduceMotion =
        preferences.reduceMotion ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        accessibility.disableAnimations ||
        accessibility.reduceMotion;

    return MaterialApp.router(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(accent: preferences.accent),
      darkTheme: AppTheme.dark(
        accent: preferences.accent,
        amoled: preferences.mode == AppThemeMode.amoled,
      ),
      themeMode: themeModeFor(preferences.mode),
      themeAnimationDuration: reduceMotion ? Duration.zero : AppMotion.standard,
      themeAnimationCurve: AppMotion.softCurve,
      routerConfig: router,
      builder: (context, child) {
        final body = NotificationRouteListener(
          child: SharedLinkListener(
            child: child ?? const SizedBox.shrink(),
          ),
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations:
                reduceMotion || MediaQuery.disableAnimationsOf(context),
          ),
          child: defaultTargetPlatform == TargetPlatform.windows
              ? WindowsShortcuts(router: router, child: body)
              : body,
        );
      },
    );
  }
}
