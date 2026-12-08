import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/splash/presentation/splash_screen.dart';

/// Holds the splash on screen briefly, then cross-fades to the app shell.
/// Replaced by warm-up work (database, settings) in phase 2.
class AppStartup extends StatefulWidget {
  const AppStartup({super.key});

  @override
  State<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends State<AppStartup> {
  Timer? _timer;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(AppMotion.splash, _finish);
  }

  void _finish() {
    if (mounted) {
      setState(() => _ready = true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = context.reduceMotion;

    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : AppMotion.gentle,
      switchInCurve: AppMotion.softCurve,
      switchOutCurve: AppMotion.softCurve,
      child: _ready
          ? const HomeScreen(key: ValueKey('home'))
          : const SplashScreen(key: ValueKey('splash')),
    );
  }
}
