import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fumic/src/models/visualizer_settings.dart';
import 'package:fumic/src/services/app_settings_repository.dart';
import 'package:fumic/src/services/playback_service.dart';
import 'package:fumic/src/widgets/settings_page.dart';

void main() {
  for (final width in [640.0, 1100.0]) {
    testWidgets(
      'Spectrum controls and mode selection at desktop width $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final repository = MemoryAppSettingsRepository();
        var settings = await repository.loadVisualizerSettings();
        Future<void> reveal(Finder finder) async {
          await Scrollable.ensureVisible(
            tester.element(finder),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
        }

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => SettingsPage(
                  folders: const [],
                  scanning: false,
                  libraryError: null,
                  audioCount: 0,
                  videoCount: 0,
                  visualizerSettings: settings,
                  onVisualizerSettingsChanged: (next) {
                    setState(
                      () =>
                          settings = VisualizerSettings.fromJson(next.toJson()),
                    );
                    repository.saveVisualizerSettings(settings);
                  },
                  onPickFolder: () {},
                  onRefreshLibrary: () {},
                  onRemoveFolder: (_) {},
                  onClearFolders: () {},
                  onPickCustomBackground: () {},
                  onResetCustomBackground: () {},
                  playback: const PlaybackSnapshot(),
                  onVolumeChanged: (_) {},
                  onSpeedChanged: (_) {},
                  onLoop: () {},
                  onShuffle: () {},
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Visualizer'));
        await tester.pumpAndSettle();
        final profilePicker = find.byType(SegmentedButton<String>);
        await reveal(profilePicker);
        await tester.tap(
          find.descendant(
            of: profilePicker,
            matching: find.text('Lightweight'),
          ),
        );
        await tester.pumpAndSettle();
        expect(settings.spectrum.profile, SpectrumProfile.lightweight);
        expect(settings.spectrum.columns, 24);
        final palette = find.byType(SegmentedButton<SpectrumPalette>);
        await reveal(palette);
        await tester.tap(find.text('Purple'));
        await tester.pumpAndSettle();
        expect(settings.spectrum.palette, SpectrumPalette.purple);

        final density = find.byWidgetPredicate(
          (w) => w is SegmentedButton<int> && w.segments.first.value == 24,
        );
        await reveal(density);
        await tester.tap(
          find.descendant(of: density, matching: find.text('64')),
        );
        await tester.pumpAndSettle();
        expect(settings.spectrum.profile, isNull);
        final stylePicker = find.byType(SegmentedButton<VisualizerStyle>);
        await reveal(stylePicker);
        await tester.tap(find.text('Neon Ring'));
        await tester.pumpAndSettle();
        expect(settings.style, VisualizerStyle.neonRing);
        expect(palette, findsNothing);
        await reveal(stylePicker);
        await tester.tap(
          find.descendant(of: stylePicker, matching: find.text('Spectrum')),
        );
        await tester.pumpAndSettle();
        expect(settings.style, VisualizerStyle.spectrum);
        expect(settings.spectrum.palette, SpectrumPalette.purple);
        expect(settings.spectrum.columns, 64);
        expect(
          (await repository.loadVisualizerSettings()).toJson(),
          settings.toJson(),
        );
      },
    );
  }
}
