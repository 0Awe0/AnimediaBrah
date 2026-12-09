import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the current build has a working WebView implementation.
///
/// Widget tests and unsupported desktop builds fall back to a plain message,
/// while "Add to library" still works for the current link.
final webViewAvailableProvider = Provider<bool>((ref) {
  return InAppWebViewPlatform.instance != null;
});
