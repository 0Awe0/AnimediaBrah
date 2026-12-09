import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../utils/web_links.dart';

/// Android share-to-app bridge.
///
/// The native side accepts `ACTION_SEND` text intents and exposes them on a
/// method channel (the intent that launched the app) and an event channel
/// (links shared while the app is already open). Other platforms return no
/// links, so callers can treat this as a no-op.
class SharedLinkService {
  SharedLinkService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
    bool? supported,
  }) : _method = methodChannel ?? const MethodChannel('animediabrah/share'),
       _events =
           eventChannel ?? const EventChannel('animediabrah/share/events'),
       _supported = supported ?? _platformSupported;

  final MethodChannel _method;
  final EventChannel _events;
  final bool _supported;

  static bool get _platformSupported {
    if (kIsWeb) {
      return false;
    }
    return Platform.isAndroid;
  }

  bool get isSupported => _supported;

  /// The link that launched the app, if any. Consumed once.
  Future<Uri?> initialLink() async {
    if (!_supported) {
      return null;
    }

    try {
      final text = await _method.invokeMethod<String>('getInitialShare');
      return text == null ? null : webUriFromText(text);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Links shared while the app is running.
  Stream<Uri> links() {
    if (!_supported) {
      return Stream<Uri>.empty();
    }

    return _events
        .receiveBroadcastStream()
        .map((event) => event is String ? webUriFromText(event) : null)
        .where((uri) => uri != null)
        .cast<Uri>();
  }
}
