import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'pcm_analysis_worker.dart';
import 'spectrum_fft.dart';

/// Shares the source decoder with Neon Ring. Spectrum keeps only two small
/// source-time windows in memory and starts each cold read near playback.
class SpectrumAnalysisService {
  SpectrumAnalysisService({String? libraryPath})
    : _libraryPath =
          libraryPath ??
          p.join(p.dirname(Platform.resolvedExecutable), 'libmpv-2.dll');

  static const _windowMs = 8000;
  final String _libraryPath;
  final _windows = <_SpectrumWindow>[];
  _SpectrumWindow? _requested;
  SendPort? _cancel;
  String? _path;
  int _rate = 25;
  int? _endOfMediaMs;
  bool _running = false, _disposed = false, _failed = false;
  bool get supported => Platform.isWindows;

  void configure(String path, int rate) {
    if (_path == path && _rate == rate) return;
    cancel();
    _windows.clear();
    _endOfMediaMs = null;
    _path = path;
    _rate = rate;
  }

  bool sample(Duration position, Duration duration, Float32List output) {
    if (!supported || _disposed || _path == null) return false;
    final ms = math.max(0, position.inMilliseconds);
    final reportedEnd = duration.inMilliseconds;
    final decodedEnd = _endOfMediaMs;
    final durationMs = decodedEnd == null || reportedEnd <= 0
        ? decodedEnd ?? reportedEnd
        : math.min(reportedEnd, decodedEnd);
    final window = _windows.reversed
        .where((window) => window.contains(ms))
        .firstOrNull;
    if (window == null) {
      final requested = _requested;
      if (requested != null &&
          (ms < requested.startMs || ms >= requested.startMs + _windowMs)) {
        cancel();
      }
      if (durationMs <= 0 || ms < durationMs) _request(math.max(0, ms - 80));
      return false;
    }
    window.sample(ms, output);
    final end = window.endMs;
    if (identical(window, _windows.last) &&
        end - ms < 1200 &&
        (durationMs <= 0 || end + 120 < durationMs)) {
      _request(math.max(0, end - 120));
    }
    return true;
  }

  void _request(int startMs) {
    if (_running || _failed) return;
    final window = _SpectrumWindow(startMs, _rate, _windowMs);
    _running = true;
    _requested = window;
    unawaited(_load(_path!, window));
  }

  Future<void> _load(String path, _SpectrumWindow window) async {
    final port = ReceivePort();
    Isolate? worker;
    try {
      worker = await Isolate.spawn(
        pcmAnalysisWorker,
        <Object>[
          port.sendPort,
          _libraryPath,
          path,
          window.startMs / 1000,
          _windowMs / 1000,
          window.rate,
        ],
        onError: port.sendPort,
        onExit: port.sendPort,
      );
      await for (final event in port.timeout(const Duration(seconds: 20))) {
        if (event is SendPort) {
          _cancel = event;
          if (_requested != window) event.send('cancel');
        } else if (event is List && event.firstOrNull is int) {
          if (_requested != window) continue;
          final first = event[0] as int;
          final values = event[1] as Float32List;
          if (window.add(first, values) && !_windows.contains(window)) {
            _windows.add(window);
            if (_windows.length > 2) _windows.removeAt(0);
          }
        } else {
          if (_requested == window) {
            if (window.frames == 0 ||
                event is! List ||
                event.firstOrNull is! Float32List) {
              _failed = true;
            } else if (window.endMs < window.startMs + _windowMs - 120) {
              _endOfMediaMs = window.endMs;
            }
          }
          break;
        }
      }
    } catch (_) {
      if (_requested == window) _failed = true;
      _cancel?.send('cancel');
      // A failed or stalled worker should never cause repeated decoder startup.
      if (_cancel == null) worker?.kill(priority: Isolate.beforeNextEvent);
    } finally {
      if (_requested == window) _requested = null;
      _cancel = null;
      _running = false;
      port.close();
    }
  }

  void cancel() {
    _requested = null;
    _failed = false;
    _cancel?.send('cancel');
  }

  void dispose() {
    _disposed = true;
    cancel();
    _windows.clear();
  }
}

class _SpectrumWindow {
  _SpectrumWindow(this.startMs, this.rate, int lengthMs)
    : values = Float32List((lengthMs * rate ~/ 1000 + 1) * SpectrumBands.count);

  final int startMs, rate;
  final Float32List values;
  int frames = 0;

  int get endMs => startMs + frames * 1000 ~/ rate;

  bool contains(int ms) => frames > 0 && ms >= startMs && ms < endMs;

  bool add(int first, Float32List batch) {
    const count = SpectrumBands.count;
    final start = first * count;
    final end = start + batch.length;
    if (first != frames || end > values.length) return false;
    values.setRange(start, end, batch);
    frames = end ~/ count;
    return true;
  }

  void sample(int ms, Float32List output) {
    const count = SpectrumBands.count;
    final index = (ms - startMs) * rate / 1000;
    final left = math.min(index.floor(), frames - 1);
    final right = math.min(left + 1, frames - 1);
    final mix = index - left;
    for (var band = 0; band < count; band++) {
      final a = values[left * count + band];
      output[band] = a + (values[right * count + band] - a) * mix;
    }
  }
}
