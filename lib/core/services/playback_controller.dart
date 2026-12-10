import 'package:material_ui/material_ui.dart';

/// A playback position and state snapshot.
@immutable
class PlaybackSnapshot {
  const PlaybackSnapshot({
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.playing = false,
    this.buffering = false,
    this.completed = false,
    this.volume = 1,
    this.rate = 1,
  });

  final Duration position;
  final Duration duration;
  final bool playing;
  final bool buffering;
  final bool completed;
  final double volume;
  final double rate;

  bool get hasDuration => duration > Duration.zero;

  double get progress {
    if (!hasDuration) {
      return 0;
    }
    return (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);
  }

  PlaybackSnapshot copyWith({
    Duration? position,
    Duration? duration,
    bool? playing,
    bool? buffering,
    bool? completed,
    double? volume,
    double? rate,
  }) {
    return PlaybackSnapshot(
      position: position ?? this.position,
      duration: duration ?? this.duration,
      playing: playing ?? this.playing,
      buffering: buffering ?? this.buffering,
      completed: completed ?? this.completed,
      volume: volume ?? this.volume,
      rate: rate ?? this.rate,
    );
  }
}

/// Small seam over the video engine so player screens stay testable.
abstract interface class PlaybackController {
  PlaybackSnapshot get snapshot;

  Stream<PlaybackSnapshot> get states;

  Future<void> open(Uri url, {Duration startAt = Duration.zero});

  Future<void> play();

  Future<void> pause();

  Future<void> seek(Duration position);

  Future<void> setVolume(double volume);

  Future<void> setRate(double rate);

  /// Selects an external subtitle file, or turns subtitles off with `null`.
  Future<void> setSubtitle(Uri? url);

  Future<void> dispose();
}
