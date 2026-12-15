import '../../src/services/playback_service.dart';

/// Short extrapolation between authoritative player position updates. Never
/// advances through buffering, pause, or a stale position stream.
class PlaybackEnergyClock {
  PlaybackEnergyClock({Duration Function()? elapsed}) : _elapsed = elapsed;
  final Duration Function()? _elapsed;
  final Stopwatch _sinceUpdate = Stopwatch();
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();

  bool update(PlaybackSnapshot next) {
    final discontinuity =
        next.currentItem?.path != _snapshot.currentItem?.path ||
        (next.position - position).inMilliseconds.abs() > 250;
    _snapshot = next;
    _sinceUpdate
      ..reset()
      ..start();
    return discontinuity;
  }

  Duration get position {
    final elapsed = _elapsed?.call() ?? _sinceUpdate.elapsed;
    var result = _snapshot.position;
    if (_snapshot.playing &&
        !_snapshot.buffering &&
        elapsed < const Duration(seconds: 1)) {
      result += Duration(
        microseconds: (elapsed.inMicroseconds * _snapshot.speed).round(),
      );
    }
    if (_snapshot.duration > Duration.zero && result > _snapshot.duration) {
      return _snapshot.duration;
    }
    return result;
  }
}
