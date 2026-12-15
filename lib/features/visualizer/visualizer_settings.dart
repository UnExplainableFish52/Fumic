import '../../src/models/fumic_theme_choice.dart';

import 'visualizer_quality.dart';
import 'visualizer_background.dart';
import 'visualizer_style.dart';

export 'visualizer_style.dart';

class VisualizerSettings {
  const VisualizerSettings({
    this.appTheme = FumicThemeChoice.materialDark,
    this.enabled = true,
    this.performanceMode = false,
    this.showBackgroundImage = true,
    this.backgroundIndex = 0,
    this.customBackgroundPath,
    this.cardOpacity = 0.35,
    this.backgroundOpacity = 0.42,
    bool? particles,
    this.showArtwork = false,
    this.startFullscreen = true,
    this.showPlayerControls = true,
    this.playerControlsHideDelaySeconds = 5,
    this.fps = 30,
    this.waveformBars = 128,
    int? particleCount,
    this.glowStrength = VisualizerGlowStrength.off,
    this.style = VisualizerStyle.spectrum,
    this.spectrum = const SpectrumSettings(),
    this.suspendWhenUnfocused = true,
    this.intensity = VisualizerIntensity.medium,
    this.backgroundMotion = true,
    this.logoPulse = true,
    this.quality = VisualizerQuality.medium,
  }) : particleCount = particleCount ?? (particles == true ? 90 : 0);

  static const defaultsVersion = 2;

  static const allowedFps = [30, 60];
  static const allowedWaveformBars = [64, 96, 128];
  static const allowedParticleCounts = [0, 40, 90, 150];

  final FumicThemeChoice appTheme;
  final bool enabled;

  // Retained for legacy settings compatibility.
  final bool performanceMode;
  final bool showBackgroundImage;
  final int backgroundIndex;
  final String? customBackgroundPath;
  final double cardOpacity;
  final double backgroundOpacity;
  final bool showArtwork;
  final bool startFullscreen;
  final bool showPlayerControls;
  final int playerControlsHideDelaySeconds;
  int get effectivePlayerControlsHideDelaySeconds =>
      playerControlsHideDelaySeconds.clamp(0, 60);
  final int fps;
  final int waveformBars;
  final VisualizerStyle style;
  final int particleCount;
  final VisualizerGlowStrength glowStrength;
  final SpectrumSettings spectrum;
  final bool suspendWhenUnfocused;
  final VisualizerIntensity intensity;
  final bool backgroundMotion;
  final bool logoPulse;
  final VisualizerQuality quality;

  bool get particles => effectiveParticleCount > 0;
  double get effectiveCardOpacity => _opacity(cardOpacity, 0.35);
  double get effectiveBackgroundOpacity => _opacity(backgroundOpacity, 0.42);
  int get effectiveBackgroundIndex =>
      backgroundIndex.clamp(0, VisualizerBackground.presets.length - 1);
  VisualizerBackground get background =>
      VisualizerBackground.presets[effectiveBackgroundIndex];
  int get effectiveFps => _closestAllowed(fps, allowedFps);
  int get effectiveWaveformBars =>
      _closestAllowed(waveformBars, allowedWaveformBars);
  int get effectiveParticleCount =>
      _closestAllowed(particleCount, allowedParticleCounts);

  Duration get frameInterval =>
      Duration(microseconds: (1000000 / effectiveFps).round());

  VisualizerSettings copyWith({
    FumicThemeChoice? appTheme,
    bool? enabled,
    bool? performanceMode,
    bool? showBackgroundImage,
    int? backgroundIndex,
    String? customBackgroundPath,
    bool clearCustomBackgroundPath = false,
    double? cardOpacity,
    double? backgroundOpacity,
    bool? particles,
    bool? showArtwork,
    bool? startFullscreen,
    bool? showPlayerControls,
    int? playerControlsHideDelaySeconds,
    int? fps,
    int? waveformBars,
    int? particleCount,
    VisualizerGlowStrength? glowStrength,
    VisualizerIntensity? intensity,
    bool? backgroundMotion,
    bool? logoPulse,
    VisualizerQuality? quality,
    VisualizerStyle? style,
    SpectrumSettings? spectrum,
    bool? suspendWhenUnfocused,
  }) {
    return VisualizerSettings(
      appTheme: appTheme ?? this.appTheme,
      style: style ?? this.style,
      spectrum: spectrum ?? this.spectrum,
      suspendWhenUnfocused: suspendWhenUnfocused ?? this.suspendWhenUnfocused,
      enabled: enabled ?? this.enabled,
      performanceMode: performanceMode ?? this.performanceMode,
      showBackgroundImage: showBackgroundImage ?? this.showBackgroundImage,
      backgroundIndex: (backgroundIndex ?? this.backgroundIndex).clamp(
        0,
        VisualizerBackground.presets.length - 1,
      ),
      customBackgroundPath: clearCustomBackgroundPath
          ? null
          : customBackgroundPath ?? this.customBackgroundPath,
      cardOpacity: _opacity(cardOpacity ?? this.cardOpacity, 0.35),
      backgroundOpacity: _opacity(
        backgroundOpacity ?? this.backgroundOpacity,
        0.42,
      ),
      showArtwork: showArtwork ?? this.showArtwork,
      startFullscreen: startFullscreen ?? this.startFullscreen,
      showPlayerControls: showPlayerControls ?? this.showPlayerControls,
      playerControlsHideDelaySeconds:
          playerControlsHideDelaySeconds ?? this.playerControlsHideDelaySeconds,
      fps: _closestAllowed(fps ?? this.fps, allowedFps),
      waveformBars: _closestAllowed(
        waveformBars ?? this.waveformBars,
        allowedWaveformBars,
      ),
      particleCount: _closestAllowed(
        particleCount ??
            (particles == null
                ? this.particleCount
                : particles
                ? 90
                : 0),
        allowedParticleCounts,
      ),
      glowStrength: glowStrength ?? this.glowStrength,
      intensity: intensity ?? this.intensity,
      backgroundMotion: backgroundMotion ?? this.backgroundMotion,
      logoPulse: logoPulse ?? this.logoPulse,
      quality: quality ?? this.quality,
    );
  }

  VisualizerSettings applyQuality(VisualizerQuality value) {
    return copyWith(
      quality: value,
      fps: value.fps,
      waveformBars: value.waveformBars,
      particleCount: value.particleCount,
      glowStrength: value.glowStrength,
      intensity: value.intensity,
    );
  }

  VisualizerSettings cycleQuality() => applyQuality(quality.next);

  VisualizerSettings toggleParticles() {
    return copyWith(particleCount: particles ? 0 : 90);
  }

  VisualizerSettings adjustIntensity(int delta) {
    return copyWith(intensity: intensity.step(delta));
  }

  factory VisualizerSettings.fromJson(Map<String, dynamic> json) {
    final legacyParticles = _bool(json['particles'], false);
    final rawParticleCount = _integer(json['particleCount']);
    return VisualizerSettings(
      appTheme: FumicThemeChoice.fromJson(json['appTheme']),
      style: VisualizerStyle.fromJson(json['style']),
      spectrum: SpectrumSettings.fromJson(json['spectrum']),
      suspendWhenUnfocused: _bool(json['suspendWhenUnfocused'], true),
      enabled: _bool(json['enabled'], true),
      performanceMode: _bool(json['performanceMode'], false),
      showBackgroundImage: _bool(json['showBackgroundImage'], true),
      backgroundIndex: _backgroundIndexFromJson(json),
      customBackgroundPath: _stringOrNull(json['customBackgroundPath']),
      cardOpacity: _opacity(_number(json['cardOpacity']) ?? 0.35, 0.35),
      backgroundOpacity: _opacity(
        _number(json['backgroundOpacity']) ?? 0.42,
        0.42,
      ),
      particles: legacyParticles,
      showArtwork: _bool(json['showArtwork'], false),
      startFullscreen: _bool(json['startFullscreen'], true),
      showPlayerControls: _bool(json['showPlayerControls'], true),
      playerControlsHideDelaySeconds:
          _integer(json['playerControlsHideDelaySeconds']) ?? 5,
      fps: _closestAllowed(_integer(json['fps']) ?? 30, allowedFps),
      waveformBars: _closestAllowed(
        _integer(json['waveformBars']) ?? 128,
        allowedWaveformBars,
      ),
      particleCount: _closestAllowed(
        rawParticleCount ?? (legacyParticles == true ? 90 : 0),
        allowedParticleCounts,
      ),
      glowStrength: json['glowStrength'] == null
          ? VisualizerGlowStrength.off
          : VisualizerGlowStrength.fromJson(json['glowStrength']),
      intensity: VisualizerIntensity.fromJson(json['intensity']),
      backgroundMotion: _bool(json['backgroundMotion'], true),
      logoPulse: _bool(json['logoPulse'], true),
      quality: VisualizerQuality.fromJson(json['quality']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'appTheme': appTheme.name,
      'enabled': enabled,
      'performanceMode': performanceMode,
      'showBackgroundImage': showBackgroundImage,
      'backgroundIndex': effectiveBackgroundIndex,
      'backgroundId': background.id,
      'backgroundCatalogVersion': VisualizerBackground.catalogVersion,
      'customBackgroundPath': customBackgroundPath,
      'cardOpacity': effectiveCardOpacity,
      'backgroundOpacity': effectiveBackgroundOpacity,
      'particles': particles,
      'style': style.name,
      'spectrum': spectrum.toJson(),
      'suspendWhenUnfocused': suspendWhenUnfocused,
      'showArtwork': showArtwork,
      'startFullscreen': startFullscreen,
      'showPlayerControls': showPlayerControls,
      'playerControlsHideDelaySeconds': effectivePlayerControlsHideDelaySeconds,
      'fps': effectiveFps,
      'waveformBars': effectiveWaveformBars,
      'particleCount': _closestAllowed(particleCount, allowedParticleCounts),
      'glowStrength': glowStrength.name,
      'intensity': intensity.name,
      'backgroundMotion': backgroundMotion,
      'logoPulse': logoPulse,
      'quality': quality.name,
      'visualizerDefaultsVersion': defaultsVersion,
    };
  }

  static int _backgroundIndexFromJson(Map<String, dynamic> json) {
    final id = json['backgroundId'];
    if (id is String) {
      final index = VisualizerBackground.presets.indexWhere(
        (background) => background.id == id,
      );
      return index < 0 ? 0 : index;
    }
    final index = _integer(json['backgroundIndex']);
    if (index == null) return 0;
    if (json['backgroundCatalogVersion'] !=
        VisualizerBackground.catalogVersion) {
      return VisualizerBackground.migrateLegacyIndex(index);
    }
    return index.clamp(0, VisualizerBackground.presets.length - 1);
  }

  static bool _bool(Object? value, bool fallback) =>
      value is bool ? value : fallback;
  static double? _number(Object? value) =>
      value is num && value.isFinite ? value.toDouble() : null;
  static int? _integer(Object? value) => _number(value)?.toInt();

  static int _closestAllowed(int value, List<int> allowed) {
    return allowed.reduce((best, option) {
      final bestDistance = (best - value).abs();
      final optionDistance = (option - value).abs();
      return optionDistance < bestDistance ? option : best;
    });
  }

  static double _opacity(double value, double fallback) =>
      value.isFinite ? value.clamp(0.0, 1.0) : fallback;

  static String? _stringOrNull(Object? value) {
    if (value is! String) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
