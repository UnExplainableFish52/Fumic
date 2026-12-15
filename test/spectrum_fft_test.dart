import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fumic/features/visualizer/spectrum_fft.dart';

void main() {
  Float32List measure(int bin, {double gain = 0.5, bool invert = false}) {
    final fft = SpectrumFft();
    for (var i = 0; i < SpectrumBands.fftSize; i++) {
      final wave =
          gain * math.sin(2 * math.pi * bin * i / SpectrumBands.fftSize);
      fft.add(wave, invert ? -wave : wave);
    }
    final power = Float32List(SpectrumBands.count);
    fft.readPower(power, 0);
    return power;
  }

  test(
    'separates bass, midrange and treble and preserves anti-phase stereo',
    () {
      for (final bin in [5, 43, 430]) {
        final inPhase = measure(bin);
        final antiPhase = measure(bin, invert: true);
        final peak = inPhase.reduce(math.max);
        final group = inPhase.indexOf(peak);
        expect(SpectrumBands.edges[group], lessThanOrEqualTo(bin));
        expect(SpectrumBands.edges[group + 1], greaterThan(bin));
        expect(peak, closeTo(0.25, 0.001));
        expect(antiPhase[group], closeTo(peak, 0.00001));
      }
      expect(measure(43, gain: 0), everyElement(0));
    },
  );

  test('sends first usable frame before filling a worker batch', () {
    final frames = <int>[];
    final lengths = <int>[];
    final collector = SpectrumPcmCollector(25, (frame, batch) {
      frames.add(frame);
      lengths.add(batch.length ~/ SpectrumBands.count);
    });
    for (var i = 0; i < SpectrumBands.fftSize ~/ 2 - 1; i++) {
      collector.add(0, 0);
    }
    expect(frames, isEmpty);
    collector.add(0, 0);
    expect(frames, [0]);
    expect(lengths, [1]);
    for (var i = 0; i < SpectrumBands.sampleRate ~/ 25 * 3; i++) {
      collector.add(0, 0);
    }
    collector.flush();
    expect(frames, [0, 1]);
    expect(lengths, [1, 3]);
  });
}
