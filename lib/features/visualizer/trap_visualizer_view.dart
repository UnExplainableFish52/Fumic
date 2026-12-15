import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../src/models/media_item.dart';
import '../../src/services/playback_service.dart';
import '../../src/theme/fumic_theme.dart';
import 'trap_visualizer_painter.dart';
import 'visualizer_controller.dart';
import 'visualizer_settings.dart';
import 'music_energy_service.dart';
import 'playback_energy_clock.dart';

class TrapVisualizerView extends StatefulWidget {
  const TrapVisualizerView({
    super.key,
    required this.item,
    required this.playback,
    required this.settings,
    this.playbackProgress,
    this.active,
  });

  final MediaItem item;
  final PlaybackSnapshot playback;
  final VisualizerSettings settings;
  final ValueListenable<PlaybackSnapshot>? playbackProgress;
  final ValueListenable<bool>? active;

  @override
  State<TrapVisualizerView> createState() => _TrapVisualizerViewState();
}

class _TrapVisualizerViewState extends State<TrapVisualizerView>
    with SingleTickerProviderStateMixin {
  late final TrapVisualizerController _controller;
  final _energy = MusicEnergyService();
  final _clock = PlaybackEnergyClock();
  String? _boundPath;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _clock.update(widget.playback);
    widget.playbackProgress?.addListener(_playbackChanged);
    widget.active?.addListener(_playbackChanged);
    _controller = TrapVisualizerController(
      vsync: this,
      settings: widget.settings,
      seed: widget.item.path.hashCode,
      playing: false,
      active: false,
      volume: widget.playback.volume,
      readEnergy: () => _energy.sample(_clock.position),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _playbackChanged();
  }

  @override
  void didUpdateWidget(covariant TrapVisualizerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playbackProgress != widget.playbackProgress) {
      oldWidget.playbackProgress?.removeListener(_playbackChanged);
      widget.playbackProgress?.addListener(_playbackChanged);
    }
    if (oldWidget.active != widget.active) {
      oldWidget.active?.removeListener(_playbackChanged);
      widget.active?.addListener(_playbackChanged);
    }
    if (oldWidget.settings != widget.settings ||
        oldWidget.item.path != widget.item.path) {
      _controller.update(
        settings: widget.settings,
        seed: widget.item.path.hashCode,
      );
    }
    _playbackChanged();
  }

  @override
  void dispose() {
    widget.playbackProgress?.removeListener(_playbackChanged);
    widget.active?.removeListener(_playbackChanged);
    _energy.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _playbackChanged() {
    final playback = widget.playbackProgress?.value ?? widget.playback;
    if (_clock.update(playback)) {
      _controller.resetMotion();
      _energy.cancel();
    }
    final playing =
        _visible &&
        (widget.active?.value ?? true) &&
        widget.settings.enabled &&
        playback.playing &&
        !playback.buffering &&
        playback.currentItem?.path == widget.item.path;
    if (playing && _boundPath != widget.item.path) {
      _boundPath = widget.item.path;
      _energy.bind(widget.item.path);
    }
    if (!playing && _controller.playing) _energy.cancel();
    _controller.update(playing: playing, active: _visible);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.settings.enabled) return const SizedBox.shrink();
    final palette = context.fumicColors;
    final colors = widget.item.colors.length >= 2
        ? widget.item.colors
        : palette.fallbackArtworkColors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 760.0;
        final maxHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 760.0;
        final rawSide = math.min(maxWidth * 0.78, maxHeight * 0.68);
        final side = math.min(760.0, math.max(280.0, rawSide));
        final discDiameter = math.min(260.0, math.max(172.0, side * 0.34));

        return SizedBox.square(
          dimension: side,
          child: RepaintBoundary(
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(side),
                  painter: TrapVisualizerPainter(
                    controller: _controller,
                    colors: colors,
                    palette: palette,
                  ),
                ),
                if (widget.settings.showArtwork)
                  AnimatedBuilder(
                    animation: _controller,
                    child: VisualizerArtwork(
                      item: widget.item,
                      neonGlow: true,
                      diameter: discDiameter,
                    ),
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _controller.logoScale,
                        child: child,
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class TrapNationVisualizer extends StatelessWidget {
  const TrapNationVisualizer({
    super.key,
    required this.item,
    required this.playback,
    required this.settings,
  });

  final MediaItem item;
  final PlaybackSnapshot playback;
  final VisualizerSettings settings;

  @override
  Widget build(BuildContext context) {
    return TrapVisualizerView(
      item: item,
      playback: playback,
      settings: settings,
    );
  }
}

class VisualizerArtwork extends StatelessWidget {
  const VisualizerArtwork({
    super.key,
    required this.item,
    required this.diameter,
    this.neonGlow = false,
  });

  final MediaItem item;
  final double diameter;
  final bool neonGlow;

  @override
  Widget build(BuildContext context) {
    final palette = context.fumicColors;
    final colors = item.colors.length >= 2
        ? item.colors
        : palette.fallbackArtworkColors;
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: palette.artworkBackdrop,
        border: Border.all(color: Colors.white.withValues(alpha: 0.34)),
        boxShadow: neonGlow
            ? [
                BoxShadow(
                  color: colors.first.withValues(alpha: 0.42),
                  blurRadius: 48,
                ),
                BoxShadow(
                  color: palette.accent.withValues(alpha: 0.20),
                  blurRadius: 24,
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: _CenterDiscContent(item: item, colors: colors),
    );
  }
}

class _CenterDiscContent extends StatelessWidget {
  const _CenterDiscContent({required this.item, required this.colors});

  final MediaItem item;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final thumbnailPath = item.thumbnailPath;
    if (thumbnailPath != null) {
      return Image.file(
        File(thumbnailPath),
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        cacheWidth: (280 * MediaQuery.devicePixelRatioOf(context)).round(),
        cacheHeight: (280 * MediaQuery.devicePixelRatioOf(context)).round(),
        errorBuilder: (context, error, stackTrace) {
          return _LogoFallback(colors: colors);
        },
      );
    }
    return _LogoFallback(colors: colors);
  }
}

class _LogoFallback extends StatelessWidget {
  const _LogoFallback({required this.colors});

  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final palette = context.fumicColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.25, -0.35),
          radius: 1.05,
          colors: [
            Color.lerp(colors.first, Colors.white, 0.08)!,
            colors.length > 1 ? colors[1] : palette.brand,
            palette.artworkBackdrop,
          ],
        ),
      ),
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.54,
          heightFactor: 0.54,
          child: Image.asset(
            'icons/fumic_logo_trans.png',
            cacheWidth: 256,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
        ),
      ),
    );
  }
}
