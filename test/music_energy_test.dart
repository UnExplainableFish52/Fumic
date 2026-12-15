import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:fumic/features/visualizer/amplitude_frame_generator.dart';
import 'package:fumic/features/visualizer/music_energy_service.dart';
import 'package:fumic/features/visualizer/visualizer_settings.dart';
import 'package:fumic/features/visualizer/visualizer_quality.dart';

void main() {
  test(
    'amplitude drives existing frame at zero playback volume; silence rests',
    () {
      final generator = AmplitudeFrameGenerator(42);
      var frame = generator.nextFrame(
        elapsed: Duration.zero,
        settings: const VisualizerSettings(),
        playing: true,
        volume: 0,
      );
      expect(frame.energy, 0);
      for (var i = 1; i <= 30; i++) {
        frame = generator.nextFrame(
          elapsed: Duration(milliseconds: i * 33),
          settings: const VisualizerSettings(),
          playing: true,
          volume: 0,
          signal: const MusicEnergy(0.3, 0.5, 0),
        );
      }
      expect(frame.energy, greaterThan(0.5));
      expect(frame.beatPulse, 0); // No synthetic beats at a steady level.
      for (var i = 31; i <= 100; i++) {
        frame = generator.nextFrame(
          elapsed: Duration(milliseconds: i * 33),
          settings: const VisualizerSettings(),
          playing: true,
          volume: 1,
        );
      }
      expect(frame.energy, lessThan(0.001));
      expect(frame.values.every((v) => v < 0.001), isTrue);
    },
  );
  test('intensity scales visual energy, not input measurements', () {
    double energy(VisualizerIntensity intensity) {
      final generator = AmplitudeFrameGenerator(1);
      var value = 0.0;
      for (var i = 0; i < 60; i++) {
        value = generator
            .nextFrame(
              elapsed: Duration(milliseconds: i * 17),
              settings: VisualizerSettings(intensity: intensity),
              playing: true,
              volume: 0,
              signal: const MusicEnergy(0.1, 0.2, 0),
            )
            .energy;
      }
      return value;
    }

    expect(
      energy(VisualizerIntensity.high),
      greaterThan(energy(VisualizerIntensity.low)),
    );
  });
  test(
    'timestamp interpolation never repeats data beyond analyzed coverage',
    () {
      final data = Float32List.fromList([0.1, 0.2, 0, 0.3, 0.6, 0.2]);
      expect(
        MusicEnergyService.sampleFeatures(data, 0.5).rms,
        closeTo(0.2, 0.0001),
      );
      expect(MusicEnergyService.sampleFeatures(data, 2), MusicEnergy.silence);
      expect(MusicEnergyService.sampleFeatures(data, -1), MusicEnergy.silence);
    },
  );
}
