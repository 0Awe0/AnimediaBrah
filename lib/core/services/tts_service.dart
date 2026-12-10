import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Text-to-speech behind a tiny seam so the reader can be tested without a
/// platform voice engine.
abstract interface class TtsService {
  /// Speaks [text]. Completes when the last word has been spoken, or when
  /// [stop] is called.
  Future<void> speak(String text);

  Future<void> pause();

  Future<void> stop();

  Future<void> setRate(double rate);
}

/// Platform TTS using the device voice.
class FlutterTtsService implements TtsService {
  FlutterTtsService({FlutterTts? engine}) : _tts = engine ?? FlutterTts();

  final FlutterTts _tts;
  bool _ready = false;
  bool _cancelled = false;

  Future<void> _ensureReady() async {
    if (_ready) {
      return;
    }
    await _tts.awaitSpeakCompletion(true);
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.48);
    await _tts.setPitch(1);
    await _tts.setVolume(1);
    _ready = true;
  }

  @override
  Future<void> speak(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    await _ensureReady();
    _cancelled = false;
    await _tts.stop();

    for (final chunk in _chunks(trimmed)) {
      if (_cancelled) {
        return;
      }
      await _tts.speak(chunk);
    }
  }

  @override
  Future<void> pause() => _tts.pause();

  @override
  Future<void> stop() async {
    _cancelled = true;
    await _tts.stop();
  }

  @override
  Future<void> setRate(double rate) async {
    await _ensureReady();
    await _tts.setSpeechRate(rate.clamp(0.2, 0.8));
  }

  /// Keeps each request short enough for every platform engine.
  Iterable<String> _chunks(String text) sync* {
    const maxLength = 3200;
    if (text.length <= maxLength) {
      yield text;
      return;
    }

    var start = 0;
    while (start < text.length) {
      var end = (start + maxLength).clamp(0, text.length);
      if (end < text.length) {
        final breakAt = text.lastIndexOf(RegExp(r'[.!?]\s'), end);
        if (breakAt > start + 600) {
          end = breakAt + 1;
        }
      }
      yield text.substring(start, end).trim();
      start = end;
    }
  }
}

final ttsServiceProvider = Provider<TtsService>((ref) => FlutterTtsService());
