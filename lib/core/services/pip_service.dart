import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Picture-in-picture entry, backed by the native Android activity.
abstract interface class PipService {
  Future<bool> isAvailable();

  Future<bool> enter();
}

class PlatformPipService implements PipService {
  static const _channel = MethodChannel('animediabrah/pip');

  @override
  Future<bool> isAvailable() async {
    try {
      return await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> enter() async {
    try {
      return await _channel.invokeMethod<bool>('enter') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Overridable so widget tests never touch a platform channel.
final pipServiceProvider = Provider<PipService>((ref) => PlatformPipService());
