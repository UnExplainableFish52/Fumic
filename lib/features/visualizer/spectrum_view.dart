import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../src/services/playback_service.dart';
import 'playback_energy_clock.dart';
import 'spectrum_analysis_service.dart';
import 'spectrum_fft.dart';
import 'visualizer_style.dart';

class SpectrumView extends StatefulWidget {
  const SpectrumView({
    super.key,
    required this.path,
    required this.playback,
    required this.settings,
    required this.centerHeight,
    this.active,
  });

  final String path;
  final ValueNotifier<PlaybackSnapshot> playback;
  final SpectrumSettings settings;
  final double centerHeight;
  final ValueNotifier<bool>? active;

  @override
  State<SpectrumView> createState() => _SpectrumViewState();
}

class _SpectrumViewState extends State<SpectrumView> {
  final _analysis = SpectrumAnalysisService();
  final _clock = PlaybackEnergyClock();
  final _power = Float32List(SpectrumBands.count);
  late final _levels = _SpectrumLevels(widget.settings.columns);
  final _elapsed = Stopwatch();
  Timer? _timer;
  bool _visible = false;
  int _lastFrameUs = 0;

  @override
  void initState() {
    super.initState();
    _analysis.configure(widget.path, widget.settings.analysisHz);
    widget.playback.addListener(_playbackChanged);
    widget.active?.addListener(_syncTimer);
    _clock.update(widget.playback.value);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant SpectrumView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playback != widget.playback) {
      oldWidget.playback.removeListener(_playbackChanged);
      widget.playback.addListener(_playbackChanged);
      _clock.update(widget.playback.value);
    }
    if (oldWidget.active != widget.active) {
      oldWidget.active?.removeListener(_syncTimer);
      widget.active?.addListener(_syncTimer);
    }
    if (oldWidget.path != widget.path ||
        oldWidget.settings.analysisHz != widget.settings.analysisHz) {
      _analysis.configure(widget.path, widget.settings.analysisHz);
      _levels.clear();
    }
    if (oldWidget.settings.columns != widget.settings.columns) {
      _levels.resize(widget.settings.columns);
    }
    if (oldWidget.settings.fps != widget.settings.fps) {
      _timer?.cancel();
      _timer = null;
    }
    _syncTimer();
  }

  void _playbackChanged() {
    if (_clock.update(widget.playback.value)) {
      _analysis.cancel();
      _levels.clear();
    }
    _syncTimer();
  }

  void _syncTimer() {
    final playback = widget.playback.value;
    final active =
        _visible &&
        (widget.active?.value ?? true) &&
        _analysis.supported &&
        playback.playing &&
        !playback.buffering &&
        playback.currentItem?.path == widget.path;
    if (active && _timer == null) {
      _elapsed
        ..reset()
        ..start();
      _lastFrameUs = 0;
      _timer = Timer.periodic(
        Duration(microseconds: (1000000 / widget.settings.fps).round()),
        _tick,
      );
    } else if (!active && _timer != null) {
      _timer?.cancel();
      _timer = null;
      _elapsed.stop();
      _analysis.cancel();
      _levels.clear();
    }
  }

  void _tick(Timer timer) {
    final now = _elapsed.elapsedMicroseconds;
    final dt = ((now - _lastFrameUs) / 1000000).clamp(0.0, 0.15);
    _lastFrameUs = now;
    final available = _analysis.sample(
      _clock.position,
      widget.playback.value.duration,
      _power,
    );
    _levels.advance(_power, available, dt);
  }

  @override
  void dispose() {
    widget.playback.removeListener(_playbackChanged);
    widget.active?.removeListener(_syncTimer);
    _timer?.cancel();
    _analysis.dispose();
    _levels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _SpectrumPainter(_levels, widget.settings, widget.centerHeight),
      child: const SizedBox.expand(),
    ),
  );
}

class _SpectrumLevels extends ChangeNotifier {
  _SpectrumLevels(int columns) : values = Float32List(columns);
  Float32List values;

  void resize(int columns) {
    values = Float32List(columns);
    notifyListeners();
  }

  void clear() {
    if (values.every((value) => value == 0)) return;
    values.fillRange(0, values.length, 0);
    notifyListeners();
  }

  void advance(Float32List powers, bool available, double dt) {
    final attack = 1 - math.exp(-dt / 0.035);
    final release = 1 - math.exp(-dt / 0.14);
    final columns = values.length;
    var changed = false;
    for (var column = 0; column < columns; column++) {
      var power = 0.0;
      if (available) {
        final begin = column * SpectrumBands.count ~/ columns;
        final end = (column + 1) * SpectrumBands.count ~/ columns;
        for (var band = begin; band < end; band++) {
          power = math.max(power, powers[band]);
        }
      }
      final target = power > 0
          ? ((10 * math.log(power) / math.ln10 + 66) / 58).clamp(0.0, 1.0)
          : 0.0;
      final old = values[column];
      final next = old + (target - old) * (target > old ? attack : release);
      final level = next < 0.003 ? 0.0 : next;
      values[column] = level;
      changed |= (old - level).abs() > 0.0001;
    }
    if (changed) notifyListeners();
  }
}

class _SpectrumPainter extends CustomPainter {
  _SpectrumPainter(this.levels, this.settings, this.centerHeight)
    : super(repaint: levels);

  final _SpectrumLevels levels;
  final SpectrumSettings settings;
  final double centerHeight;
  final _paint = Paint()..isAntiAlias = false;
  List<Paint> _paints = const [];
  Size? _size;
  double _height = 0, _step = 0, _width = 0;
  int _columns = 0;

  void _configure(Size size, int columns) {
    _size = size;
    _columns = columns;
    _height = math.max(
      0,
      math.min(
        size.height * settings.height / 2,
        (size.height - centerHeight) / 2 - 10,
      ),
    );
    _step = size.width / columns;
    _width = _step * (1 - settings.spacing);
    _paint.shader = null;
    _paints = switch (settings.palette) {
      SpectrumPalette.equalizer => [
        _paint
          ..shader =
              const LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Color(0xFF69DB83),
                  Color(0xFFE3D95B),
                  Color(0xFFF3A451),
                  Color(0xFFFA6863),
                ],
                stops: [0, 0.52, 0.76, 1],
              ).createShader(
                Rect.fromLTWH(0, size.height - _height, size.width, _height),
              ),
      ],
      SpectrumPalette.rainbow => [
        for (var index = 0; index < columns; index++)
          Paint()
            ..isAntiAlias = false
            ..color = HSVColor.fromAHSV(
              1,
              index * 300 / columns,
              0.60,
              0.94,
            ).toColor(),
      ],
      SpectrumPalette.cyan => [_paint..color = const Color(0xFF6DDFE7)],
      SpectrumPalette.purple => [_paint..color = const Color(0xFFC29CF8)],
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final values = levels.values;
    if (_size != size || _columns != values.length) {
      _configure(size, values.length);
    }
    if (_height <= 0) return;
    _drawBars(canvas, size, values);
    if (settings.placement == SpectrumPlacement.mirrored) {
      canvas.save();
      canvas.translate(0, size.height);
      canvas.scale(1, -1);
      _drawBars(canvas, size, values);
      canvas.restore();
    }
  }

  void _drawBars(Canvas canvas, Size size, Float32List values) {
    for (var index = 0; index < values.length; index++) {
      final height = values[index] * _height;
      if (height < 1) continue;
      final x = index * _step + (_step - _width) / 2;
      canvas.drawRect(
        Rect.fromLTWH(x, size.height - height, _width, height),
        _paints.length == 1 ? _paints.first : _paints[index],
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpectrumPainter oldDelegate) =>
      oldDelegate.levels != levels ||
      oldDelegate.centerHeight != centerHeight ||
      oldDelegate.settings.height != settings.height ||
      oldDelegate.settings.spacing != settings.spacing ||
      oldDelegate.settings.columns != settings.columns ||
      oldDelegate.settings.palette != settings.palette ||
      oldDelegate.settings.placement != settings.placement;
}
