import 'dart:math' as math;

import 'spectrum_frame.dart';
import 'music_energy_service.dart';
import 'visualizer_settings.dart';

class AmplitudeFrameGenerator {
  AmplitudeFrameGenerator(int seed) {
    _random = math.Random(seed);
  }

  late math.Random _random;
  var _values = <double>[];
  var _noiseSeeds = <double>[];
  var _bass = 0.0;
  var _mids = 0.0;
  var _highs = 0.0;
  var _energy = 0.0;
  var _beatPulse = 0.0;
  var _lastPulseTime = -1.0;
  var _lastElapsedSeconds = 0.0;
  var _timeSeconds = 0.0;

  void reset(int seed) {
    _random = math.Random(seed);
    _values = <double>[];
    _noiseSeeds = <double>[];
    _bass = 0;
    _mids = 0;
    _highs = 0;
    _energy = 0;
    _beatPulse = 0;
    _lastPulseTime = -1;
    _lastElapsedSeconds = 0;
    _timeSeconds = 0;
  }

  SpectrumFrame nextFrame({
    required Duration elapsed,
    required VisualizerSettings settings,
    required bool playing,
    required double volume,
    MusicEnergy signal = MusicEnergy.silence,
  }) {
    final bars = settings.effectiveWaveformBars;
    _ensureBars(bars);

    final elapsedSeconds =
        elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final deltaSeconds = _lastElapsedSeconds == 0
        ? 0.0
        : (elapsedSeconds - _lastElapsedSeconds).clamp(0.0, 0.10).toDouble();
    _lastElapsedSeconds = elapsedSeconds;

    final active = playing;
    if (!active) {
      return _decayToSilence(bars);
    }

    _timeSeconds += deltaSeconds;
    final time = _timeSeconds;
    // Compatibility slots for the existing painter: all three are envelopes
    // of overall amplitude, never frequency bands. No scheduled beats/drops.
    final level = signal.rms < 0.001
        ? 0.0
        : math.pow(signal.rms.clamp(0.0, 1.0), 0.65).toDouble();
    final intensity = settings.intensity.scale;
    final target = (level * 1.55 * intensity).clamp(0.0, 1.0);
    final beatDetected =
        signal.transient > 0.025 && time - _lastPulseTime > 0.10;
    if (beatDetected) _lastPulseTime = time;
    double smooth(double old, double next, double attack, double release) {
      final dt = deltaSeconds > 0
          ? deltaSeconds
          : settings.frameInterval.inMicroseconds / 1e6;
      return _lerp(
        old,
        next,
        1 - math.exp(-dt / (next > old ? attack : release)),
      );
    }

    _bass = smooth(_bass, target, 0.025, 0.22);
    _mids = smooth(_mids, target * 0.85, 0.05, 0.28);
    _highs = smooth(_highs, target * 0.65, 0.015, 0.14);
    _energy = smooth(_energy, target, 0.035, 0.22);
    final pulseTarget = beatDetected
        ? (signal.transient * 5 + signal.peak * 0.25).clamp(0.0, 1.0)
        : 0.0;
    _beatPulse = smooth(_beatPulse, pulseTarget, 0.012, 0.14);

    for (var index = 0; index < bars; index++) {
      final t = index / bars;
      final angle = t * math.pi * 2;
      final mirror = 1 - ((t - 0.5).abs() * 2).clamp(0.0, 1.0);
      final wideWave = math.sin(angle * 3.0 + time * 2.1) * 0.5 + 0.5;
      final midWave = math.sin(angle * 9.0 - time * 3.4) * 0.5 + 0.5;
      final highWave = math.sin(angle * 27.0 + time * 6.6) * 0.5 + 0.5;
      final shimmer =
          math.sin(time * (2.2 + (index % 9) * 0.18) + _noiseSeeds[index]) *
              0.5 +
          0.5;
      final stereoBias = 0.76 + math.pow(mirror, 1.4).toDouble() * 0.36;
      final target =
          (_bass * (0.46 + wideWave * 0.72) * stereoBias) +
          (_mids * (0.20 + midWave * 0.46)) +
          (_highs * (0.10 + highWave * 0.30) * shimmer) +
          (_beatPulse * 0.24);
      final smoothing =
          1 -
          math.exp(
            -math.max(deltaSeconds, 0.001) / (beatDetected ? 0.035 : 0.07),
          );
      _values[index] = _lerp(_values[index], target.clamp(0.0, 1.0), smoothing);
    }

    return SpectrumFrame(
      values: List<double>.from(_values, growable: false),
      bass: _bass,
      mids: _mids,
      highs: _highs,
      energy: _energy,
      beatPulse: _beatPulse,
      beatDetected: beatDetected,
      timeSeconds: time,
    );
  }

  SpectrumFrame _decayToSilence(int bars) {
    _bass = _lerp(_bass, 0, 0.18);
    _mids = _lerp(_mids, 0, 0.18);
    _highs = _lerp(_highs, 0, 0.18);
    _energy = _lerp(_energy, 0, 0.22);
    _beatPulse = _lerp(_beatPulse, 0, 0.28);
    for (var index = 0; index < bars; index++) {
      _values[index] = _lerp(_values[index], 0, 0.24);
    }
    return SpectrumFrame(
      values: List<double>.from(_values, growable: false),
      bass: _bass,
      mids: _mids,
      highs: _highs,
      energy: _energy,
      beatPulse: _beatPulse,
      beatDetected: false,
      timeSeconds: _timeSeconds,
    );
  }

  void _ensureBars(int bars) {
    if (_values.length == bars && _noiseSeeds.length == bars) {
      return;
    }
    _values = List<double>.filled(bars, 0, growable: false);
    _noiseSeeds = List<double>.generate(
      bars,
      (_) => _random.nextDouble() * math.pi * 2,
      growable: false,
    );
  }

  double _lerp(num a, num b, double t) {
    return a + (b - a) * t;
  }
}
