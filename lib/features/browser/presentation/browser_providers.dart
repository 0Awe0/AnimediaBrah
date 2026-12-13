import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final openBraveProvider = Provider<Future<bool> Function(Uri)>((ref) {
  return _openBrave;
});

Future<bool> _openBrave(Uri uri) async {
  if ((uri.scheme != 'https' && uri.scheme != 'http') || uri.host.isEmpty) {
    return false;
  }

  if (Platform.isAndroid) {
    try {
      return await const MethodChannel('animediabrah/brave')
              .invokeMethod<bool>('open', uri.toString()) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  if (Platform.isWindows) {
    final environment = Platform.environment;
    for (final folder in [
      'ProgramFiles',
      'ProgramFiles(x86)',
      'LOCALAPPDATA',
    ]) {
      final root = environment[folder];
      if (root == null || root.isEmpty) continue;
      final brave = File(
        '$root\\BraveSoftware\\Brave-Browser\\Application\\brave.exe',
      );
      if (!await brave.exists()) continue;
      try {
        await Process.start(brave.path, [
          uri.toString(),
        ], mode: ProcessStartMode.detached);
        return true;
      } on ProcessException {
        // Try the next standard installation location.
      }
    }
  }
  return false;
}
