import 'dart:math' as math;
import 'dart:typed_data';

/// Groups contiguous FFT bins, widening the lowest groups where needed.
class SpectrumBands {
  static const count = 64;
  static const sampleRate = 48000;
  static const fftSize = 2048;
  static final edges = _makeEdges();

  static List<int> _makeEdges() {
    const first = 2; // 46.875 Hz
    const last = 683; // about 16 kHz
    final edges = List<int>.filled(count + 1, 0);
    edges[0] = first;
    edges[count] = last;
    for (var index = 1; index < count; index++) {
      final logarithmic = first * math.pow(last / first, index / count);
      edges[index] = logarithmic.round().clamp(
        edges[index - 1] + 1,
        last - (count - index),
      );
    }
    return List.unmodifiable(edges);
  }
}

/// A packed stereo FFT. Positive and negative bin powers recover the sum of
/// both channels' power in one transform, including anti-phase stereo.
class SpectrumFft {
  SpectrumFft() {
    for (var index = 0; index < _size; index++) {
      var reversed = 0;
      for (var bits = index, bit = _size; bit > 1; bit >>= 1, bits >>= 1) {
        reversed = (reversed << 1) | (bits & 1);
      }
      _bitReversed[index] = reversed;
      _window[index] = 0.5 - 0.5 * math.cos(2 * math.pi * index / _size);
    }
    for (var index = 0; index < _size ~/ 2; index++) {
      final angle = -2 * math.pi * index / _size;
      _cos[index] = math.cos(angle);
      _sin[index] = math.sin(angle);
    }
  }

  static const _size = SpectrumBands.fftSize;
  final _left = Float32List(_size), _right = Float32List(_size);
  final _real = Float64List(_size), _imag = Float64List(_size);
  final _window = Float64List(_size);
  final _cos = Float64List(_size ~/ 2), _sin = Float64List(_size ~/ 2);
  final _bitReversed = Uint16List(_size);
  var _write = 0;

  void add(double left, double right) {
    _left[_write] = left;
    _right[_write] = right;
    _write = (_write + 1) & (_size - 1);
  }

  void readPower(Float32List target, int offset) {
    for (var index = 0; index < _size; index++) {
      final sample = (_write + index) & (_size - 1);
      final destination = _bitReversed[index];
      _real[destination] = _left[sample] * _window[index];
      _imag[destination] = _right[sample] * _window[index];
    }
    for (var width = 2; width <= _size; width *= 2) {
      final half = width ~/ 2;
      final step = _size ~/ width;
      for (var start = 0; start < _size; start += width) {
        for (var offset = 0; offset < half; offset++) {
          final a = start + offset;
          final b = a + half;
          final phase = offset * step;
          final real = _real[b] * _cos[phase] - _imag[b] * _sin[phase];
          final imaginary = _real[b] * _sin[phase] + _imag[b] * _cos[phase];
          _real[b] = _real[a] - real;
          _imag[b] = _imag[a] - imaginary;
          _real[a] += real;
          _imag[a] += imaginary;
        }
      }
    }
    final edges = SpectrumBands.edges;
    for (var band = 0; band < SpectrumBands.count; band++) {
      var power = 0.0;
      for (var bin = edges[band]; bin < edges[band + 1]; bin++) {
        final reflected = _size - bin;
        final a = _real[bin], b = _imag[bin];
        final c = _real[reflected], d = _imag[reflected];
        power = math.max(power, a * a + b * b + c * c + d * d);
      }
      // Correct for stereo averaging and the Hann window's coherent gain.
      target[offset + band] = power * (4 / (_size * _size));
    }
  }
}

class SpectrumPcmCollector {
  SpectrumPcmCollector(int rate, this.onBatch)
    : _hop = SpectrumBands.sampleRate ~/ rate;

  final void Function(int firstFrame, Float32List values) onBatch;
  final int _hop;
  final _fft = SpectrumFft();
  final _batch = Float32List(8 * SpectrumBands.count);
  int _untilFrame = SpectrumBands.fftSize ~/ 2;
  int _count = 0, _sent = 0;

  void add(double left, double right) {
    _fft.add(left, right);
    if (--_untilFrame != 0) return;
    _untilFrame = _hop;
    _fft.readPower(_batch, _count * SpectrumBands.count);
    _count++;
    if (_sent == 0 || _count == 8) flush();
  }

  void flush() {
    if (_count == 0) return;
    // Isolate messages copy the typed view before this buffer is reused.
    onBatch(
      _sent,
      Float32List.sublistView(_batch, 0, _count * SpectrumBands.count),
    );
    _sent += _count;
    _count = 0;
  }
}
