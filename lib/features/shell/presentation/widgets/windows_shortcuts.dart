import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../app_destinations.dart';

class WindowsShortcuts extends StatelessWidget {
  const WindowsShortcuts({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  static const _numberKeys = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
  ];

  void _open(String path) {
    if (router.state.matchedLocation != path) {
      router.push(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        for (var index = 0; index < appDestinations.length; index++)
          SingleActivator(
            _numberKeys[index],
            control: true,
            includeRepeats: false,
          ): () =>
              router.go(appDestinations[index].route),
        const SingleActivator(
          LogicalKeyboardKey.keyK,
          control: true,
          includeRepeats: false,
        ): () =>
            _open('/search'),
        const SingleActivator(
          LogicalKeyboardKey.keyH,
          control: true,
          includeRepeats: false,
        ): () =>
            _open('/history'),
        const SingleActivator(
          LogicalKeyboardKey.comma,
          control: true,
          includeRepeats: false,
        ): () =>
            _open('/settings'),
        const SingleActivator(
          LogicalKeyboardKey.arrowLeft,
          alt: true,
          includeRepeats: false,
        ): () {
          if (router.canPop()) router.pop();
        },
      },
      child: Focus(autofocus: true, skipTraversal: true, child: child),
    );
  }
}
