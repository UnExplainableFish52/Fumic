enum VisualizerStyle {
  neonRing('Neon Ring'),
  spectrum('Spectrum');

  const VisualizerStyle(this.label);
  final String label;

  static VisualizerStyle fromJson(Object? value) => switch (value) {
    'spectrum' || 'elasticRing' || 'minimalPulse' => spectrum,
    _ => neonRing,
  };
}

enum SpectrumPlacement { mirrored, bottomOnly }

enum SpectrumPalette { equalizer, rainbow, cyan, purple }

enum SpectrumProfile {
  lightweight('Lightweight', 15, 24, 15),
  balanced('Balanced', 30, 40, 25),
  high('High', 60, 64, 40);

  const SpectrumProfile(this.label, this.fps, this.columns, this.analysisHz);
  final String label;
  final int fps, columns, analysisHz;
}

class SpectrumSettings {
  const SpectrumSettings({
    this.fps = 30,
    this.columns = 40,
    this.placement = SpectrumPlacement.mirrored,
    this.palette = SpectrumPalette.equalizer,
    this.height = 0.4,
    this.spacing = 0.24,
  });

  static const frameRates = [15, 30, 60];
  static const columnCounts = [24, 40, 64];
  final int fps, columns;
  final SpectrumPlacement placement;
  final SpectrumPalette palette;
  final double height, spacing;

  SpectrumProfile? get profile {
    for (final preset in SpectrumProfile.values) {
      if (fps == preset.fps && columns == preset.columns) return preset;
    }
    return null;
  }

  // Column count changes the display grouping, while cadence controls DSP work.
  int get analysisHz => SpectrumProfile.values
      .firstWhere((preset) => preset.fps == fps)
      .analysisHz;

  SpectrumSettings applyProfile(SpectrumProfile profile) =>
      copyWith(fps: profile.fps, columns: profile.columns);

  SpectrumSettings copyWith({
    int? fps,
    int? columns,
    SpectrumPlacement? placement,
    SpectrumPalette? palette,
    double? height,
    double? spacing,
  }) => SpectrumSettings(
    fps: frameRates.contains(fps) ? fps! : this.fps,
    columns: columnCounts.contains(columns) ? columns! : this.columns,
    placement: placement ?? this.placement,
    palette: palette ?? this.palette,
    height: _range(height, this.height, 0.1, 0.7),
    spacing: _range(spacing, this.spacing, 0.08, 0.55),
  );

  static SpectrumSettings fromJson(Object? value) {
    const defaults = SpectrumSettings();
    if (value is! Map) return defaults;
    return defaults.copyWith(
      fps: value['fps'] is int ? value['fps'] as int : null,
      columns: value['columns'] is int ? value['columns'] as int : null,
      placement: SpectrumPlacement.values.firstWhere(
        (entry) => entry.name == value['placement'],
        orElse: () => defaults.placement,
      ),
      palette: SpectrumPalette.values.firstWhere(
        (entry) => entry.name == value['palette'],
        orElse: () => defaults.palette,
      ),
      height: _number(value['height']),
      spacing: _number(value['spacing']),
    );
  }

  Map<String, Object> toJson() => {
    'fps': fps,
    'columns': columns,
    'placement': placement.name,
    'palette': palette.name,
    'height': height,
    'spacing': spacing,
  };

  static double? _number(Object? value) =>
      value is num ? value.toDouble() : null;

  static double _range(
    double? value,
    double fallback,
    double min,
    double max,
  ) => value != null && value.isFinite ? value.clamp(min, max) : fallback;
}
