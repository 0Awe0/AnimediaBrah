import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/library/presentation/update_providers.dart';
import 'router.dart';

/// Opens the library when the user taps a "new chapters" notification.
///
/// Warm taps stream in through the notification service. A cold start is
/// checked once through its launch details, so the app no longer lands on Home
/// and forgets why it was opened.
class NotificationRouteListener extends ConsumerStatefulWidget {
  const NotificationRouteListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationRouteListener> createState() =>
      _NotificationRouteListenerState();
}

class _NotificationRouteListenerState
    extends ConsumerState<NotificationRouteListener> {
  StreamSubscription<String>? _subscription;

  @override
  void initState() {
    super.initState();
    final notifications = ref.read(notificationServiceProvider);
    _subscription = notifications.routes.listen(_openRoute);
    unawaited(
      notifications.initialRoute().then((route) {
        if (route != null) {
          _openRoute(route);
        }
      }),
    );
  }

  void _openRoute(String route) {
    if (!mounted || !route.startsWith('/')) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(routerProvider).go(route);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
