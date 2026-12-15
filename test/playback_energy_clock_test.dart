import 'package:flutter_test/flutter_test.dart';
import 'package:fumic/features/visualizer/playback_energy_clock.dart';
import 'package:fumic/src/services/playback_service.dart';

void main() {
  test(
    'clock follows speed, pause, buffering, seeks, loops and stale updates',
    () {
      var elapsed = Duration.zero;
      final clock = PlaybackEnergyClock(elapsed: () => elapsed);
      var state = const PlaybackSnapshot(
        playing: true,
        position: Duration(seconds: 10),
      );
      clock.update(state);
      elapsed = const Duration(milliseconds: 100);
      expect(clock.position.inMilliseconds, 10100);
      state = state.copyWith(
        speed: 3,
        position: const Duration(milliseconds: 10100),
      );
      elapsed = Duration.zero;
      clock.update(state);
      elapsed = const Duration(milliseconds: 100);
      expect(clock.position.inMilliseconds, 10400);
      clock.update(state.copyWith(playing: false));
      expect(clock.position, state.position);
      clock.update(state.copyWith(buffering: true));
      expect(clock.position, state.position);
      elapsed = Duration.zero;
      expect(
        clock.update(state.copyWith(position: const Duration(seconds: 80))),
        isTrue,
      );
      expect(clock.position.inSeconds, 80);
      expect(clock.update(state.copyWith(position: Duration.zero)), isTrue);
      expect(clock.position, Duration.zero);
      elapsed = const Duration(seconds: 2);
      expect(clock.position, Duration.zero);
    },
  );
}
