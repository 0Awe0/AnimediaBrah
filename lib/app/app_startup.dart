import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/platform/shared_link_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/web_links.dart';
import '../features/splash/presentation/splash_screen.dart';
import 'providers.dart';

/// Holds the splash on screen briefly, then enters the adaptive shell or opens
/// a link that was shared with the app. Replaced by real warm-up work later.
class AppStartup extends ConsumerStatefulWidget {
  const AppStartup({super.key});

  @override
  ConsumerState<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends ConsumerState<AppStartup> {
  Timer? _timer;
  bool _timerDone = false;
  bool _shareChecked = false;
  bool _navigated = false;
  Uri? _sharedUri;

  @override
  void initState() {
    super.initState();
    _timer = Timer(AppMotion.splash, () {
      _timerDone = true;
      _continue();
    });

    final sharedLinks = ref.read(sharedLinkServiceProvider);
    if (sharedLinks.isSupported) {
      _loadSharedLink(sharedLinks);
    } else {
      _shareChecked = true;
    }
  }

  Future<void> _loadSharedLink(SharedLinkService sharedLinks) async {
    final uri = await sharedLinks.initialLink();
    if (!mounted) {
      return;
    }
    _sharedUri = uri;
    _shareChecked = true;
    _continue();
  }

  void _continue() {
    if (_navigated || !_timerDone || !_shareChecked || !mounted) {
      return;
    }
    _navigated = true;

    final shared = _sharedUri;
    if (shared != null) {
      context.go(browseLocationFor(shared, importOnly: true));
    } else {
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
