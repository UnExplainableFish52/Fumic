import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fumic/src/models/visualizer_settings.dart';
import 'package:fumic/src/services/app_settings_repository.dart';

void main() {
  test('theme and Spectrum settings survive JSON disk persistence', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fumic_visualizer_',
    );
    addTearDown(() => directory.delete(recursive: true));
    final repository = JsonAppSettingsRepository(supportDirectory: directory);
    final settings = VisualizerSettings(
      appTheme: FumicThemeChoice.original,
      showArtwork: false,
      enabled: false,
      suspendWhenUnfocused: false,
      particleCount: 40,
      spectrum: const SpectrumSettings(
        palette: SpectrumPalette.cyan,
      ).applyProfile(SpectrumProfile.lightweight),
    );
    await repository.saveVisualizerSettings(settings);
    final restored = await repository.loadVisualizerSettings();
    expect(restored.toJson(), settings.toJson());
  });

  test(
    'rapid opacity saves keep the final slider values in readable JSON',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'fumic_opacity_test_',
      );
      addTearDown(() => directory.delete(recursive: true));
      final repository = JsonAppSettingsRepository(supportDirectory: directory);
      await Future.wait([
        for (var i = 0; i <= 30; i++)
          repository.saveVisualizerSettings(
            VisualizerSettings(
              cardOpacity: i / 30,
              backgroundOpacity: 1 - i / 30,
            ),
          ),
      ]);
      final restored = await repository.loadVisualizerSettings();
      expect(restored.effectiveCardOpacity, 1);
      expect(restored.effectiveBackgroundOpacity, 0);
    },
  );
}
