import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'spectrum_fft.dart';

/// A separate libmpv handle. Never shares volume, filters or audio output with
/// the audible player. All FFI, pipe reads and statistics run off the UI isolate.
void pcmAnalysisWorker(List<Object> args) async {
  final reply = args[0] as SendPort;
  final commands = ReceivePort();
  var cancelled = false;
  commands.listen((_) => cancelled = true);
  reply.send(commands.sendPort);
  try {
    final data = await _decode(
      args[1] as String,
      args[2] as String,
      args[3] as double,
      args[4] as double,
      () => cancelled,
      args.length == 6
          ? SpectrumPcmCollector(
              args[5] as int,
              (first, values) => reply.send([first, values]),
            )
          : null,
    );
    reply.send([data, null]);
  } catch (error) {
    reply.send([null, error.toString()]);
  } finally {
    commands.close();
  }
}

Future<Float32List> _decode(
  String dll,
  String path,
  double start,
  double length,
  bool Function() cancelled,
  SpectrumPcmCollector? spectrum,
) async {
  if (!Platform.isWindows) throw UnsupportedError('Windows PCM analysis');
  final mpv = DynamicLibrary.open(dll);
  final create = mpv
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        'mpv_create',
      );
  final option = mpv
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>),
        int Function(Pointer<Void>, Pointer<Utf8>, Pointer<Utf8>)
      >('mpv_set_option_string');
  final initialize = mpv
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('mpv_initialize');
  final command = mpv
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Pointer<Utf8>>),
        int Function(Pointer<Void>, Pointer<Pointer<Utf8>>)
      >('mpv_command');
  final wait = mpv
      .lookupFunction<
        Pointer<_Event> Function(Pointer<Void>, Double),
        Pointer<_Event> Function(Pointer<Void>, double)
      >('mpv_wait_event');
  final destroy = mpv
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('mpv_terminate_destroy');
  final win = DynamicLibrary.open('kernel32.dll');
  final pipeCreate = win
      .lookupFunction<
        Pointer<Void> Function(
          Pointer<Utf16>,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Pointer<Void>,
        ),
        Pointer<Void> Function(
          Pointer<Utf16>,
          int,
          int,
          int,
          int,
          int,
          int,
          Pointer<Void>,
        )
      >('CreateNamedPipeW');
  final connect = win
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Void>),
        int Function(Pointer<Void>, Pointer<Void>)
      >('ConnectNamedPipe');
  final read = win
      .lookupFunction<
        Int32 Function(
          Pointer<Void>,
          Pointer<Void>,
          Uint32,
          Pointer<Uint32>,
          Pointer<Void>,
        ),
        int Function(
          Pointer<Void>,
          Pointer<Void>,
          int,
          Pointer<Uint32>,
          Pointer<Void>,
        )
      >('ReadFile');
  final close = win
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('CloseHandle');
  final lastError = win.lookupFunction<Uint32 Function(), int Function()>(
    'GetLastError',
  );
  final pipeName =
      '\\\\.\\pipe\\LOCAL\\fumic_${pid}_${DateTime.now().microsecondsSinceEpoch}_${math.Random.secure().nextInt(1 << 30)}';
  final name = pipeName.toNativeUtf16();
  // Inbound, byte mode, nonblocking, reject remote clients, one instance.
  final pipe = pipeCreate(name, 0x80001, 0x9, 1, 65536, 65536, 0, nullptr);
  calloc.free(name);
  if (pipe.address == 0xffffffffffffffff) {
    throw StateError('CreateNamedPipe: ${lastError()}');
  }
  final handle = create();
  final buffer = calloc<Uint8>(65536);
  final samples = ByteData.sublistView(buffer.asTypedList(65536));
  final received = calloc<Uint32>();
  final allocations = <Pointer<Utf8>>[];
  Pointer<Utf8> string(String s) {
    final p = s.toNativeUtf8();
    allocations.add(p);
    return p;
  }

  final argv = calloc<Pointer<Utf8>>(3);
  try {
    if (handle == nullptr) throw StateError('mpv_create failed');
    final options = {
      'config': 'no',
      'terminal': 'no',
      'vid': 'no',
      'sid': 'no',
      'ao': 'pcm',
      'ao-pcm-file': pipeName,
      'ao-pcm-waveheader': 'no',
      'audio-format': 'float',
      'audio-samplerate': '48000',
      'audio-channels': 'stereo',
      'volume': '100',
      'mute': 'no',
      'speed': '1',
      'hr-seek': 'yes',
      'start': '$start',
      'length': '$length',
    };
    for (final e in options.entries) {
      if (option(handle, string(e.key), string(e.value)) < 0) {
        throw StateError('Unsupported analysis option: ${e.key}');
      }
    }
    if (initialize(handle) < 0) {
      throw StateError('Analysis initialization failed');
    }
    argv[0] = string('loadfile');
    argv[1] = string(path);
    if (command(handle, argv) < 0) throw StateError('Analysis open failed');
    final features = <double>[];
    var connected = false, ended = false;
    var pending = 0;
    var squares = 0.0, peak = 0.0, previousRms = 0.0;
    var count = 0;
    final deadline = Stopwatch()..start();
    // One feature per 480 stereo sample frames (10 ms), combining channel
    // powers rather than downmixing, so anti-phase stereo never cancels out.
    while (!cancelled() && deadline.elapsed < const Duration(seconds: 15)) {
      if (!connected) {
        connected = connect(pipe, nullptr) != 0 || lastError() == 535;
      }
      var hadData = false;
      if (connected &&
          read(
                pipe,
                (buffer + pending).cast(),
                65536 - pending,
                received,
                nullptr,
              ) !=
              0 &&
          received.value > 0) {
        hadData = true;
        final length = pending + received.value;
        final usable = length ~/ 8 * 8;
        pending = length - usable;
        for (var i = 0; i < usable; i += 8) {
          final left = samples.getFloat32(i, Endian.little);
          final right = samples.getFloat32(i + 4, Endian.little);
          if (!left.isFinite || !right.isFinite) {
            throw StateError('Invalid PCM');
          }
          if (spectrum != null) {
            spectrum.add(left, right);
            continue;
          }
          squares += left * left + right * right;
          peak = math.max(peak, math.max(left.abs(), right.abs()));
          count += 2;
          if (count == 960) {
            final rms = math.sqrt(squares / count);
            final transient = math.max(0.0, rms - previousRms);
            features.addAll([rms, peak, transient]);
            previousRms += (rms - previousRms) * 0.08;
            count = 0;
            squares = 0;
            peak = 0;
          }
        }
        for (var i = 0; i < pending; i++) {
          buffer[i] = buffer[usable + i];
        }
      }
      for (var i = 0; i < 32; i++) {
        final event = wait(handle, 0).ref;
        if (event.id == 0) break;
        if (event.id == 7) ended = true; // MPV_EVENT_END_FILE
      }
      if (ended && !hadData) break;
      // Yield for cancellation and bound decode throughput / UI contention.
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    if (cancelled()) throw StateError('Analysis cancelled');
    if (!ended) throw StateError('Analysis timed out');
    if (spectrum != null) {
      spectrum.flush();
      return Float32List(0);
    }
    if (count > 0) features.addAll([math.sqrt(squares / count), peak, 0]);
    if (features.isEmpty) throw StateError('No decoded audio');
    return Float32List.fromList(features);
  } finally {
    // Close the consumer first: a blocked native writer then exits on broken
    // pipe before terminate_destroy joins the decoder threads.
    close(pipe);
    if (handle != nullptr) destroy(handle);
    calloc.free(buffer);
    calloc.free(received);
    calloc.free(argv);
    for (final p in allocations) {
      calloc.free(p);
    }
  }
}

final class _Event extends Struct {
  @Int32()
  external int id;
  @Int32()
  external int error;
  @Uint64()
  external int userdata;
  external Pointer<Void> data;
}
