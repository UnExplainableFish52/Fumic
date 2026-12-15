import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path/path.dart' as p;

import '../../features/visualizer/spectrum_view.dart';
import '../../features/visualizer/trap_visualizer_view.dart';
import '../models/media_item.dart';
import '../models/media_kind.dart';
import '../models/visualizer_settings.dart';
import '../services/playback_service.dart';
import '../theme/fumic_theme.dart';
import 'shared.dart';
import 'wallpaper_image.dart';
import 'full_player_surface.dart';

class VisualizerView extends StatelessWidget {
  const VisualizerView({
    super.key,
    required this.item,
    required this.playback,
    required this.playbackProgress,
    required this.videoController,
    required this.settings,
    required this.onBackToLibrary,
    this.activity,
    this.visualizerActive,
    required this.onPlayPause,
    required this.onNext,
    required this.onPrevious,
    required this.onLoop,
    required this.onShuffle,
    required this.onMute,
    required this.onSpeedChanged,
    required this.onSeekFraction,
  });

  final MediaItem item;
  final PlaybackSnapshot playback;
  final ValueNotifier<PlaybackSnapshot> playbackProgress;
  final VideoController? videoController;
  final VisualizerSettings settings;
  final VoidCallback onBackToLibrary;
  final Listenable? activity;
  final ValueNotifier<bool>? visualizerActive;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onLoop;
  final VoidCallback onShuffle;
  final VoidCallback onMute;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<double> onSeekFraction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 808;
        final audio = item.kind == MediaKind.audio;
        final spectrum =
            audio &&
            settings.enabled &&
            settings.style == VisualizerStyle.spectrum;
        final neon =
            audio &&
            settings.enabled &&
            settings.style == VisualizerStyle.neonRing;
        final staticArtwork = audio && !neon && settings.showArtwork;
        final showAudioTitle = audio && playback.currentItem?.path == item.path;
        final artDiameter = staticArtwork
            ? math.min(
                224.0,
                math.min(
                  constraints.maxWidth * 0.35,
                  constraints.maxHeight * 0.28,
                ),
              )
            : 0.0;
        final height = constraints.maxHeight;
        final center = height / 2;
        final neonBottom = compact ? 250.0 : 208.0;
        final fontSize = compact ? 18.0 : 22.0;
        final titleHeight = math.min(
          height * 0.18,
          MediaQuery.textScalerOf(context).scale(fontSize) * 1.35 + 4,
        );
        final titleTop = math
            .max(
              center + math.min(24.0, height * 0.06) - titleHeight / 2,
              // The pulsing Neon disc is at most 260 logical pixels wide.
              neon && settings.showArtwork
                  ? (height + 32 - neonBottom) / 2 + 150
                  : 0.0,
            )
            .clamp(0.0, height - titleHeight)
            .toDouble();
        final artBottom = showAudioTitle
            ? titleTop - 12
            : center + artDiameter / 2;
        final artTop = math.max(0.0, artBottom - artDiameter);
        final centerHeight =
            2.0 *
            math.max(
              math.min(32.0, center),
              math.max(
                showAudioTitle ? titleTop + titleHeight - center : 0.0,
                staticArtwork ? center - artTop : 0.0,
              ),
            );
        return FullPlayerSurface(
          settings: settings,
          activity: activity,
          controlsBackdrop: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: audio ? const [0, 0.64, 1] : null,
                colors: audio
                    ? const [
                        Colors.transparent,
                        Colors.transparent,
                        Color(0x80000000),
                      ]
                    : const [
                        Color(0x14000000),
                        Color(0x2E000000),
                        Color(0xB8000000),
                      ],
              ),
            ),
          ),
          content: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: _Background(
                    item: item,
                    controller: videoController,
                    settings: settings,
                  ),
                ),
              ),
              if (spectrum)
                Positioned.fill(
                  child: SpectrumView(
                    path: item.path,
                    playback: playbackProgress,
                    settings: settings.spectrum,
                    centerHeight: centerHeight,
                    active: visualizerActive,
                  ),
                ),
              if (staticArtwork && artDiameter > 0)
                Positioned(
                  left: (constraints.maxWidth - artDiameter) / 2,
                  top: artTop,
                  child: VisualizerArtwork(item: item, diameter: artDiameter),
                ),
              if (neon)
                Positioned.fill(
                  top: 32,
                  bottom: neonBottom,
                  child: Center(
                    child: TrapVisualizerView(
                      item: item,
                      playback: playback,
                      playbackProgress: playbackProgress,
                      settings: settings,
                      active: visualizerActive,
                    ),
                  ),
                ),
              if (showAudioTitle)
                Positioned(
                  left: 24,
                  right: 24,
                  top: titleTop,
                  height: titleHeight,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Text(
                        playback.embeddedTitle ??
                            p.basenameWithoutExtension(item.path),
                        key: const ValueKey('immersive-track-title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.fumicColors.immersiveTitle,
                          fontSize: fontSize,
                          fontWeight: FontWeight.w500,
                          shadows: const [
                            Shadow(color: Colors.black87, offset: Offset(0, 1)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          controls: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: ValueListenableBuilder<PlaybackSnapshot>(
                valueListenable: playbackProgress,
                builder: (context, progress, _) => RepaintBoundary(
                  child: _FullPlayerControls(
                    item: item,
                    playback: progress,
                    onPlayPause: onPlayPause,
                    onNext: onNext,
                    onPrevious: onPrevious,
                    onLoop: onLoop,
                    onShuffle: onShuffle,
                    onMute: onMute,
                    onSpeedChanged: onSpeedChanged,
                    onSeekFraction: onSeekFraction,
                    onBackToLibrary: onBackToLibrary,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Background extends StatelessWidget {
  const _Background({
    required this.item,
    required this.controller,
    required this.settings,
  });

  final MediaItem item;
  final VideoController? controller;
  final VisualizerSettings settings;

  @override
  Widget build(BuildContext context) {
    if (item.kind == MediaKind.video && controller != null) {
      return ColoredBox(
        color: Colors.black,
        child: Video(
          controller: controller!,
          fit: BoxFit.contain,
          controls: null,
        ),
      );
    }

    final palette = context.fumicColors;
    final dimming = settings.effectiveBackgroundOpacity;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (settings.showBackgroundImage)
          WallpaperImage(settings: settings)
        else
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: palette.isOriginal
                    ? item.colors
                    : palette.libraryBackdrop,
              ),
            ),
          ),
        Positioned.fill(
          child: ColoredBox(
            color: palette.background.withValues(
              // Keep wallpaper highlights visible while retaining both slider endpoints.
              alpha: settings.showBackgroundImage ? dimming * dimming : dimming,
            ),
          ),
        ),
        if (settings.enabled &&
            settings.backgroundMotion &&
            settings.style == VisualizerStyle.neonRing)
          CustomPaint(painter: _VisualizerBackgroundPainter(palette)),
      ],
    );
  }
}

class _FullPlayerControls extends StatelessWidget {
  const _FullPlayerControls({
    required this.item,
    required this.playback,
    required this.onPlayPause,
    required this.onNext,
    required this.onPrevious,
    required this.onLoop,
    required this.onShuffle,
    required this.onMute,
    required this.onSpeedChanged,
    required this.onSeekFraction,
    required this.onBackToLibrary,
  });

  final MediaItem item;
  final PlaybackSnapshot playback;
  final VoidCallback onPlayPause;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onLoop;
  final VoidCallback onShuffle;
  final VoidCallback onMute;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<double> onSeekFraction;
  final VoidCallback onBackToLibrary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        final transport = PlaybackTransport(
          playback: playback,
          onPlayPause: onPlayPause,
          onPrevious: onPrevious,
          onNext: onNext,
          onLoop: onLoop,
          onShuffle: onShuffle,
          large: true,
        );
        final utilities = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlaybackSpeedControl(
              speed: playback.speed,
              onChanged: onSpeedChanged,
              compact: true,
            ),
            const SizedBox(width: 12),
            PlaybackMuteButton(volume: playback.volume, onTap: onMute),
            const SizedBox(width: 12),
            RoundIconButton(
              icon: Icons.grid_view_rounded,
              tooltip: 'Back to library (F / E / Esc)',
              onTap: onBackToLibrary,
            ),
          ],
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item.kind == MediaKind.video) ...[
              Text(
                item.title.replaceAll('_', ' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: compact ? 18 : 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(
                      formatDuration(playback.position),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.fumicColors.timestamp,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ProgressTrack(
                      position: playback.position,
                      duration: playback.duration,
                      buffered: playback.buffered,
                      onSeekFraction: onSeekFraction,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 56,
                    child: Text(
                      playback.duration > Duration.zero
                          ? formatDuration(playback.duration)
                          : item.durationLabel,
                      maxLines: 1,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.fumicColors.timestamp,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (compact) ...[
              transport,
              const SizedBox(height: 12),
              utilities,
            ] else
              SizedBox(
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(alignment: Alignment.center, child: transport),
                    Align(alignment: Alignment.centerRight, child: utilities),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _VisualizerBackgroundPainter extends CustomPainter {
  const _VisualizerBackgroundPainter(this.palette);

  final FumicPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final ridgePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.08);
    for (var i = 0; i < 9; i++) {
      final y = size.height * (0.36 + i * 0.055);
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= size.width; x += 80) {
        path.lineTo(x, y + math.sin((x / 120) + i) * 36);
      }
      canvas.drawPath(path, ridgePaint);
    }

    final dotPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 100; i++) {
      final x = (i * 73 % size.width).toDouble();
      final y = (i * 41 % size.height).toDouble();
      dotPaint.color = Color.lerp(
        palette.visualizerDetail,
        palette.accent,
        (i % 7) / 7,
      )!.withValues(alpha: 0.18 + (i % 5) * 0.04);
      canvas.drawCircle(Offset(x, y), 3 + (i % 6).toDouble(), dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VisualizerBackgroundPainter oldDelegate) {
    return oldDelegate.palette != palette;
  }
}
