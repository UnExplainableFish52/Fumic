import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'pcm_analysis_worker.dart';

class MusicEnergy {
  const MusicEnergy(this.rms, this.peak, this.transient);
  static const silence = MusicEnergy(0, 0, 0);
  final double rms, peak, transient;
}

/// Features are indexed by source-media time, independent of output volume and
/// playback rate. One cancellable job at a time; eight RAM segments, 256 on disk.
class MusicEnergyService {
  MusicEnergyService({Directory? cacheDirectory, String? libraryPath})
    : _cacheDirectory = cacheDirectory,
      _libraryPath = libraryPath;
  final Directory? _cacheDirectory;
  final String? _libraryPath;
  static const segmentMs = 30000;
  final _segments = <int, Float32List>{};
  final _failed = <int>{};
  String? _path, _identity;
  Directory? _directory;
  SendPort? _cancel;
  Future<void> _tail = Future<void>.value();
  int _generation = 0;
  int? _wanted, _loading;
  bool _disposed = false, _ready = false;
  int? _lastMs;
  String? lastError;

  Future<void> bind(String path) async {
    final generation = ++_generation;
    _cancel?.send('cancel');
    _path = path;
    _ready = false;
    _identity = null;
    _segments.clear();
    _lastMs = null;
    _failed.clear();
    _wanted = null;
    if (!Platform.isWindows) return;
    try {
      final stat = await File(path).stat();
      if (stat.type != FileSystemEntityType.file) return;
      final directory =
          _cacheDirectory ??
          Directory(
            p.join(
              (await getApplicationSupportDirectory()).path,
              'music_energy_v1',
            ),
          );
      await directory.create(recursive: true);
      if (_disposed || generation != _generation) return;
      // Two independent 32-bit hashes keep names short and deterministic.
      final key =
          '$path|${stat.size}|${stat.modified.microsecondsSinceEpoch}|v1';
      int hash(int seed) {
        var h = seed;
        for (final b in utf8.encode(key)) {
          h = ((h ^ b) * 16777619) & 0xffffffff;
        }
        return h;
      }

      _identity =
          '${hash(2166136261).toRadixString(16)}_${hash(333555777).toRadixString(16)}';
      _directory = directory;
      _ready = true;
    } catch (error) {
      lastError = '$error';
    }
  }

  MusicEnergy sample(Duration position) {
    if (!_ready || _disposed) return MusicEnergy.silence;
    final ms = math.max(0, position.inMilliseconds);
    final segment = ms ~/ segmentMs;
    final values = _segments.remove(segment);
    if (values == null) {
      _request(segment);
      return MusicEnergy.silence;
    }
    _segments[segment] = values;
    // Warm the next segment shortly before the boundary.
    if (ms % segmentMs > segmentMs - 5000) _request(segment + 1);
    final signal = sampleFeatures(values, (ms % segmentMs) / 10);
    var transient = signal.transient;
    final previous = _lastMs;
    if (previous != null &&
        ms >= previous &&
        ms - previous < 250 &&
        previous ~/ segmentMs == segment) {
      for (
        var i = previous % segmentMs ~/ 10 + 1;
        i <= ms % segmentMs ~/ 10 && i * 3 + 2 < values.length;
        i++
      ) {
        transient = math.max(transient, values[i * 3 + 2]);
      }
    }
    _lastMs = ms;
    return MusicEnergy(signal.rms, signal.peak, transient);
  }

  static MusicEnergy sampleFeatures(Float32List values, double index) {
    final count = values.length ~/ 3;
    if (count == 0 || index < 0 || index >= count) return MusicEnergy.silence;
    final a = index.floor(), b = math.min(a + 1, count - 1);
    final t = index - a;
    double at(int field) =>
        values[a * 3 + field] * (1 - t) + values[b * 3 + field] * t;
    return MusicEnergy(at(0), at(1), at(2));
  }

  void _request(int segment) {
    if (_segments.containsKey(segment) || _failed.contains(segment)) return;
    _wanted = segment;
    if (_loading == segment) return;
    if (_loading != null) {
      _cancel?.send('cancel');
      return;
    }
    _loading = segment;
    final generation = _generation;
    _tail = _tail.then((_) => _load(segment, generation)).whenComplete(() {
      _loading = null;
      final wanted = _wanted;
      if (!_disposed &&
          _ready &&
          wanted != null &&
          !_segments.containsKey(wanted) &&
          !_failed.contains(wanted)) {
        _request(wanted);
      }
    });
  }

  Future<void> _load(int segment, int generation) async {
    if (_disposed || generation != _generation) return;
    final file = File(p.join(_directory!.path, '${_identity}_$segment.bin'));
    try {
      Float32List? data;
      if (await file.exists()) {
        final size = await file.length();
        if (size > 0 && size <= 36012 && size % 12 == 0) {
          final bytes = await file.readAsBytes();
          data = Float32List.view(
            bytes.buffer,
            bytes.offsetInBytes,
            bytes.length ~/ 4,
          );
          if (data.any((v) => !v.isFinite || v < 0 || v > 16)) data = null;
        }
      }
      if (data == null) {
        if (_disposed || generation != _generation || _wanted != segment) {
          return;
        }
        final port = ReceivePort();
        try {
          await Isolate.spawn(pcmAnalysisWorker, <Object>[
            port.sendPort,
            _libraryPath ??
                p.join(p.dirname(Platform.resolvedExecutable), 'libmpv-2.dll'),
            _path!,
            segment == 0 ? 0.0 : segment * 30.0 - 0.3,
            segment == 0 ? 30.0 : 30.3,
          ], onError: port.sendPort);
          await for (final event in port.timeout(const Duration(seconds: 20))) {
            if (event is SendPort) {
              _cancel = event;
              if (_disposed ||
                  generation != _generation ||
                  _wanted != segment) {
                event.send('cancel');
              }
            } else if (event is List) {
              if (event[0] is! Float32List) throw StateError('${event.last}');
              data = event[0] as Float32List;
              // Pre-roll warms transient detection across segment boundaries.
              if (segment > 0) {
                data = Float32List.fromList(
                  data.sublist(math.min(90, data.length)),
                );
              }
              break;
            }
          }
        } finally {
          _cancel = null;
          port.close();
        }
        if (data == null) throw StateError('No worker result');
        if (_disposed || generation != _generation || _wanted != segment) {
          return;
        }
        try {
          final temp = File('${file.path}.tmp');
          await temp.writeAsBytes(data.buffer.asUint8List(), flush: true);
          if (await file.exists()) await file.delete();
          await temp.rename(file.path);
          await _trimDisk();
        } catch (_) {
          /* Disk cache is optional; keep usable RAM features. */
        }
      }
      if (_disposed || generation != _generation) return;
      _segments[segment] = data;
      while (_segments.length > 8) {
        _segments.remove(_segments.keys.first);
      }
      lastError = null;
    } catch (error) {
      if (generation == _generation &&
          _wanted == segment &&
          !_disposed &&
          !error.toString().contains('cancelled')) {
        _failed.add(segment);
        if (_failed.length > 64) _failed.remove(_failed.first);
        lastError = '$error';
      }
    }
  }

  Future<void> _trimDisk() async {
    final files = <File>[];
    await for (final entry in _directory!.list()) {
      if (entry is File && entry.path.endsWith('.bin')) files.add(entry);
    }
    if (files.length <= 256) return;
    final dated = [for (final f in files) (f, await f.lastModified())];
    dated.sort((a, b) => a.$2.compareTo(b.$2));
    for (final entry in dated.take(files.length - 256)) {
      await entry.$1.delete();
    }
  }

  void cancel() {
    _wanted = null;
    _lastMs = null;
    _cancel?.send('cancel');
  }

  void dispose() {
    _disposed = true;
    ++_generation;
    cancel();
    _segments.clear();
  }
}
