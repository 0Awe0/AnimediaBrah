import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/utils/web_links.dart';
import 'providers.dart';
import 'router.dart';

/// Opens links shared from other Android apps while AnimediaBrah is running.
/// The first link of a cold start is handled by [AppStartup].
class SharedLinkListener extends ConsumerStatefulWidget {
  const SharedLinkListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SharedLinkListener> createState() => _SharedLinkListenerState();
}

class _SharedLinkListenerState extends ConsumerState<SharedLinkListener> {
  StreamSubscription<Uri>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = ref
        .read(sharedLinkServiceProvider)
        .links()
        .listen(_openLink);
  }

  void _openLink(Uri uri) {
    if (!mounted) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(routerProvider).go(browseLocationFor(uri, importOnly: true));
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
