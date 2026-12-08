import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../features/splash/presentation/splash_screen.dart';

/// Holds the splash on screen briefly, then enters the adaptive shell.
/// Replaced by real warm-up work (database, settings) in phase 2.
class AppStartup extends StatefulWidget {
  const AppStartup({super.key});

  @override
  State<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends State<AppStartup> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(AppMotion.splash, _continue);
  }

  void _continue() {
    if (mounted) {
      context.go('/home');
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SplashScreen();
}
