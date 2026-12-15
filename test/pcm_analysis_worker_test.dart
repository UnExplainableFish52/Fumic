import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:fumic/features/visualizer/pcm_analysis_worker.dart';
import 'package:fumic/features/visualizer/music_energy_service.dart';
import 'package:fumic/features/visualizer/spectrum_analysis_service.dart';
import 'package:fumic/features/visualizer/spectrum_fft.dart';

void main() {
  final dll = File(
    'build/windows/x64/runner/Release/libmpv-2.dll',
  ).absolute.path;
  test(
    'bundled decoder: PCM levels, exact segment timing and cancellation',
    () async {
      final file = File('.dart_tool/pcm-analysis-fixture.wav');
      const rate = 48000;
      final bytes = ByteData(44 + rate * 4 * 4);
      void text(int offset, String value) {
        for (var i = 0; i < value.length; i++) {
          bytes.setUint8(offset + i, value.codeUnitAt(i));
        }
      }

      text(0, 'RIFF');
      bytes.setUint32(4, bytes.lengthInBytes - 8, Endian.little);
      text(8, 'WAVEfmt ');
      bytes.setUint32(16, 16, Endian.little);
      bytes.setUint16(20, 1, Endian.little);
      bytes.setUint16(22, 2, Endian.little);
      bytes.setUint32(24, rate, Endian.little);
      bytes.setUint32(28, rate * 4, Endian.little);
      bytes.setUint16(32, 4, Endian.little);
      bytes.setUint16(34, 16, Endian.little);
      text(36, 'data');
      bytes.setUint32(40, bytes.lengthInBytes - 44, Endian.little);
      for (var i = 0; i < rate * 4; i++) {
        final amplitude = i < rate
            ? 0.0
            : i < rate * 2
            ? 0.1
            : i < rate * 3
            ? 0.8
            : 0.0;
        final value =
            (math.sin(i * 2 * math.pi * 500 / rate) * amplitude * 32767)
                .round();
        bytes.setInt16(44 + i * 4, value, Endian.little);
        bytes.setInt16(46 + i * 4, -value, Endian.little);
      }
      await file.writeAsBytes(bytes.buffer.asUint8List());
      addTearDown(() async {
        if (await file.exists()) await file.delete();
      });
      Future<List<dynamic>> decode(
        double start,
        double length, {
        bool cancel = false,
        String? source,
      }) async {
        final port = ReceivePort();
        await Isolate.spawn(pcmAnalysisWorker, <Object>[
          port.sendPort,
          dll,
          source ?? file.absolute.path,
          start,
          length,
        ]);
        try {
          await for (final event in port.timeout(const Duration(seconds: 20))) {
            if (event is SendPort) {
              if (cancel) event.send('cancel');
            } else {
              return event as List<dynamic>;
            }
          }
        } finally {
          port.close();
        }
        throw StateError('No worker result');
      }

      final fullResult = await decode(0, 4);
      expect(fullResult[1], isNull);
      final full = fullResult[0] as Float32List;
      expect(full.length ~/ 3, closeTo(400, 1));
      expect(full[50 * 3], lessThan(0.001));
      expect(full[150 * 3], closeTo(0.1 / math.sqrt2, 0.003));
      expect(full[250 * 3], closeTo(0.8 / math.sqrt2, 0.003));
      expect(full[350 * 3], lessThan(0.001));
      final seekResult = await decode(2.25, 0.5);
      expect(seekResult[1], isNull);
      final seek = seekResult[0] as Float32List;
      expect(seek.length ~/ 3, closeTo(50, 1));
      expect(seek[0], closeTo(full[225 * 3], 0.003));
      final compressed = File('Fumic_PV.mp4');
      if (compressed.existsSync()) {
        final reference = await decode(0, 5, source: compressed.absolute.path);
        final offset = await decode(
          2.25,
          0.5,
          source: compressed.absolute.path,
        );
        expect(reference[1], isNull);
        expect(offset[1], isNull);
        final baseline = reference[0] as Float32List;
        final slice = offset[0] as Float32List;
        for (var i = 0; i < 40; i++) {
          expect(
            slice[i * 3],
            closeTo(baseline[(225 + i) * 3], 0.015),
            reason: 'compressed seek alignment at frame $i',
          );
        }
      }
      final cancelled = await decode(0, 4, cancel: true);
      expect(cancelled[1], contains('cancelled'));

      final spectrum = SpectrumAnalysisService(libraryPath: dll);
      addTearDown(spectrum.dispose);
      spectrum.configure(file.absolute.path, 25);
      final powers = Float32List(SpectrumBands.count);
      const duration = Duration(seconds: 4);
      Future<double> readAt(Duration position) async {
        for (var i = 0; i < 200; i++) {
          if (spectrum.sample(position, duration, powers)) {
            return powers.reduce(math.max);
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        throw StateError('No spectrum at $position');
      }

      final quietPower = await readAt(const Duration(milliseconds: 1500));
      final bin = (500 * SpectrumBands.fftSize / rate).round();
      final group = powers.indexOf(quietPower);
      expect(SpectrumBands.edges[group], lessThanOrEqualTo(bin));
      expect(SpectrumBands.edges[group + 1], greaterThan(bin));
      expect(quietPower, greaterThan(0.003));
      spectrum.cancel();
      expect(
        await readAt(const Duration(milliseconds: 2500)),
        greaterThan(quietPower * 40),
      );

      final cache = await Directory(
        '.dart_tool/energy-cache-test-${DateTime.now().microsecondsSinceEpoch}',
      ).create();
      addTearDown(() async {
        await for (final entry in cache.list()) {
          await entry.delete();
        }
        await cache.delete();
      });
      for (var i = 0; i < 257; i++) {
        await File(
          '${cache.path}/unused_$i.bin',
        ).writeAsBytes(Float32List(3).buffer.asUint8List());
      }
      Future<MusicEnergy> measured(MusicEnergyService service) async {
        for (var i = 0; i < 200; i++) {
          final signal = service.sample(const Duration(milliseconds: 1500));
          if (signal.rms > 0) return signal;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        throw StateError('No analysis: ${service.lastError}');
      }

      final service = MusicEnergyService(
        cacheDirectory: cache,
        libraryPath: dll,
      );
      await service.bind(file.absolute.path);
      expect((await measured(service)).rms, closeTo(0.1 / math.sqrt2, 0.003));
      service.dispose();
      expect(
        await cache.list().where((f) => f.path.endsWith('.bin')).length,
        lessThanOrEqualTo(256),
      );
      // A second service succeeds from disk even with an unusable decoder path.
      final cached = MusicEnergyService(
        cacheDirectory: cache,
        libraryPath: 'missing.dll',
      );
      await cached.bind(file.absolute.path);
      expect((await measured(cached)).rms, closeTo(0.1 / math.sqrt2, 0.003));
      cached.dispose();
    },
    skip: !Platform.isWindows || !File(dll).existsSync(),
  );
}
