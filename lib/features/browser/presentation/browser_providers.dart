import 'dart:io';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/providers.dart';
import '../../../core/storage/app_paths.dart';

/// Whether the current build has a working WebView implementation.
///
/// Widget tests and unsupported desktop builds fall back to a plain message,
/// while "Add to library" still works for the current link.
final webViewAvailableProvider = Provider<bool>((ref) {
  return InAppWebViewPlatform.instance != null;
});

/// Packaged executables live in a read-only directory. Keep Windows browser
/// state in the active profile's writable data folder instead.
final windowsWebViewEnvironmentProvider = FutureProvider<WebViewEnvironment>((
  ref,
) async {
  final directory =
      ref.watch(profileDirectoryProvider) ?? await appDataDirectory();
  await directory.create(recursive: true);
  final environment = await WebViewEnvironment.create(
    settings: WebViewEnvironmentSettings(
      userDataFolder: Directory(p.join(directory.path, 'webview'))
          .absolute
          .path,
    ),
  );
  if (ref.mounted) {
    ref.onDispose(environment.dispose);
  } else {
    environment.dispose();
  }
  return environment;
});
