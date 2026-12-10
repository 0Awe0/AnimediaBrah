import 'dart:async';

import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/services/playback_controller.dart';

/// media_kit backed playback for HLS, DASH, and MP4 streams.
class MediaKitPlaybackController implements PlaybackController {
  MediaKitPlaybackController() {
    _videoController = VideoController(_player);
    _subscriptions.addAll([
      _player.stream.position.listen((_) => _emit()),
      _player.stream.duration.listen((_) => _emit()),
      _player.stream.playing.listen((_) => _emit()),
      _player.stream.buffering.listen((_) => _emit()),
      _player.stream.completed.listen((_) => _emit()),
      _player.stream.volume.listen((_) => _emit()),
      _player.stream.rate.listen((_) => _emit()),
    ]);
    _emit();
  }

  final Player _player = Player();
  late final VideoController _videoController;
  final StreamController<PlaybackSnapshot> _states =
      StreamController<PlaybackSnapshot>.broadcast();
  final List<StreamSubscription<Object?>> _subscriptions = [];
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();

  VideoController get videoController => _videoController;

  @override
  PlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<PlaybackSnapshot> get states => _states.stream;

  @override
  Future<void> open(Uri url, {Duration startAt = Duration.zero}) async {
    await _player.open(Media(url.toString()));
    if (startAt > Duration.zero) {
      await _player.seek(startAt);
    }
    _emit();
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0) * 100);

  @override
  Future<void> setRate(double rate) => _player.setRate(rate.clamp(0.25, 2.0));

  @override
  Future<void> setSubtitle(Uri? url) => _player.setSubtitleTrack(
    url == null ? SubtitleTrack.no() : SubtitleTrack.uri(url.toString()),
  );

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _player.dispose();
    await _states.close();
  }

  void _emit() {
    final state = _player.state;
    final next = PlaybackSnapshot(
      position: state.position,
      duration: state.duration,
      playing: state.playing,
      buffering: state.buffering,
      completed: state.completed,
      volume: (state.volume / 100).clamp(0.0, 1.0),
      rate: state.rate,
    );
    _snapshot = next;
    if (!_states.isClosed) {
      _states.add(next);
    }
  }
}
