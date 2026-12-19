import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

mixin PlayerFullscreen<T extends StatefulWidget> on State<T> {
  static const _window = MethodChannel('animediabrah/player');
  bool fullscreen = false;

  bool _handleEscape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        ModalRoute.of(context)?.isCurrent != true) {
      return false;
    }
    exitFullscreen();
    return true;
  }

  void exitFullscreen() => setFullscreen(false);

  void setFullscreen(bool enabled) {
    if (!mounted || enabled == fullscreen) return;
    setState(() => fullscreen = enabled);
    _applyFullscreen(enabled);
  }

  void _applyFullscreen(bool enabled) {
    if (enabled) {
      HardwareKeyboard.instance.addHandler(_handleEscape);
    } else {
      HardwareKeyboard.instance.removeHandler(_handleEscape);
    }
    if (Platform.isWindows || Platform.isAndroid) {
      _window.invokeMethod<void>('setFullscreen', enabled);
    } else {
      SystemChrome.setEnabledSystemUIMode(
        enabled ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
      );
    }
  }

  @override
  void dispose() {
    if (fullscreen) _applyFullscreen(false);
    super.dispose();
  }
}
