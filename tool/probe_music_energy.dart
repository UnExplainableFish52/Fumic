import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:fumic/features/visualizer/pcm_analysis_worker.dart';
import 'package:fumic/features/visualizer/spectrum_fft.dart';

/// Runs the production decoder without Flutter rendering or audio output.
Future<void> main(List<String> args) async {
  if (args.length < 2 || args.length > 5) {
    stderr.writeln(
      'Usage: dart run tool/probe_music_energy.dart <libmpv DLL> <media> '
      '[start seconds] [length seconds] [FFT frames/sec or 0 for energy]',
    );
    exitCode = 2;
    return;
  }
  final start = args.length > 2 ? double.tryParse(args[2]) : 0.0;
  final length = args.length > 3 ? double.tryParse(args[3]) : 30.0;
  final rate = args.length > 4 ? int.tryParse(args[4]) : 0;
  if (start == null ||
      !start.isFinite ||
      start < 0 ||
      length == null ||
      !length.isFinite ||
      length <= 0 ||
      ![0, 15, 25, 40].contains(rate)) {
    stderr.writeln('Invalid start, length, or analysis rate.');
    exitCode = 2;
    return;
  }
  final port = ReceivePort();
  final elapsed = Stopwatch()..start();
  var frames = 0;
  int? firstMs;
  try {
    await Isolate.spawn(
      pcmAnalysisWorker,
      <Object>[
        port.sendPort,
        File(args[0]).absolute.path,
        File(args[1]).absolute.path,
        start,
        length,
        if (rate != 0) rate!,
      ],
      onError: port.sendPort,
      onExit: port.sendPort,
    );
    await for (final event in port.timeout(const Duration(seconds: 20))) {
      if (event is SendPort) continue;
      if (event is List && event.firstOrNull is int) {
        firstMs ??= elapsed.elapsedMilliseconds;
        frames += (event[1] as Float32List).length ~/ SpectrumBands.count;
      } else if (event is List && event.firstOrNull is Float32List) {
        if (rate == 0) frames = (event[0] as Float32List).length ~/ 3;
        firstMs ??= elapsed.elapsedMilliseconds;
        stdout.writeln(
          'rate=$rate frames=$frames firstMs=$firstMs '
          'elapsedMs=${elapsed.elapsedMilliseconds} peakRSS=${ProcessInfo.maxRss}',
        );
        break;
      } else {
        stderr.writeln(
          'Analysis unavailable. ${event is List ? event.last : ''}',
        );
        exitCode = 1;
        break;
      }
    }
  } finally {
    port.close();
  }
}
