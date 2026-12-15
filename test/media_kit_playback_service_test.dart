import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fumic/src/models/media_item.dart';
import 'package:fumic/src/models/media_kind.dart';
import 'package:fumic/src/services/media_kit_playback_service.dart';
import 'package:media_kit/media_kit.dart';

void main() {
  final libmpv = File('build/windows/x64/runner/Release/libmpv-2.dll').absolute;

  test(
    'embedded title follows the native player without changing library names',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      MediaKit.ensureInitialized(libmpv: libmpv.path);
      final directory = await Directory(
        '.dart_tool',
      ).absolute.createTemp('title-test-');
      final tagged = File(
        '${directory.path}${Platform.pathSeparator}Tagged filename.wav',
      );
      final untagged = File(
        '${directory.path}${Platform.pathSeparator}Untagged filename.wav',
      );
      addTearDown(() async {
        if (await tagged.exists()) await tagged.delete();
        if (await untagged.exists()) await untagged.delete();
        await directory.delete();
      });
      await tagged.writeAsBytes(_wav('Embedded track title'));
      await untagged.writeAsBytes(_wav());

      final service = MediaKitPlaybackService();
      addTearDown(service.dispose);
      final queue = [
        for (final (file, title) in [
          (tagged, 'Tagged filename'),
          (untagged, 'Untagged filename'),
        ])
          MediaItem(
            path: file.path,
            title: title,
            artist: 'Artist',
            kind: MediaKind.audio,
            colors: const [Colors.black],
          ),
      ];
      await service.openQueue(queue, 0, play: false);
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (service.snapshot.embeddedTitle == null &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(service.snapshot.embeddedTitle, 'Embedded track title');
      expect(service.snapshot.currentItem?.title, 'Tagged filename');
      expect(service.snapshot.currentItem?.artist, 'Artist');
      expect(service.snapshot.playing, isFalse);

      await service.openQueue(queue, 1, play: false);
      expect(service.snapshot.currentItem?.title, 'Untagged filename');
      expect(service.snapshot.embeddedTitle, isNull);
    },
    skip: !Platform.isWindows || !libmpv.existsSync(),
  );

  test(
    'shuffle toggle keeps current queue item when playback order changes',
    () {
      expect(playbackIndexForQueueIndex([0, 1, 2, 3], 2), 2);
      expect(playbackIndexForQueueIndex([2, 0, 3, 1], 2), 0);
      expect(playbackIndexForQueueIndex([0, 1, 2, 3], 3), 3);
    },
  );

  test('missing current queue item falls back to first playback item', () {
    expect(playbackIndexForQueueIndex([0, 1, 2], 9), 0);
  });

  test('next and previous move from the current item in shuffled order', () {
    const order = [2, 0, 3, 1];

    expect(playbackIndexAfterMove(order, 2, 1), 1);
    expect(playbackIndexAfterMove(order, 0, 1), 2);
    expect(playbackIndexAfterMove(order, 2, -1), 3);
  });

  test('next after disabling shuffle continues in normal queue order', () {
    const normalOrder = [0, 1, 2, 3];

    expect(playbackIndexForQueueIndex(normalOrder, 2), 2);
    expect(playbackIndexAfterMove(normalOrder, 2, 1), 3);
    expect(playbackIndexAfterMove(normalOrder, 2, -1), 1);
  });

  test('playback movement wraps without jumping to the top early', () {
    const normalOrder = [0, 1, 2, 3];

    expect(playbackIndexAfterMove(normalOrder, 3, 1), 0);
    expect(playbackIndexAfterMove(normalOrder, 0, -1), 3);
  });
}

Uint8List _wav([String? title]) {
  List<int> uint16(int value) => [value & 255, (value >> 8) & 255];
  List<int> uint32(int value) => [...uint16(value), ...uint16(value >> 16)];
  List<int> chunk(String id, List<int> payload) => [
    ...ascii.encode(id),
    ...uint32(payload.length),
    ...payload,
    if (payload.length.isOdd) 0,
  ];
  const rate = 16000;
  final contents = [
    ...ascii.encode('WAVE'),
    ...chunk('fmt ', [
      ...uint16(1),
      ...uint16(1),
      ...uint32(rate),
      ...uint32(rate * 2),
      ...uint16(2),
      ...uint16(16),
    ]),
    if (title != null)
      ...chunk('LIST', [
        ...ascii.encode('INFO'),
        ...chunk('INAM', [...utf8.encode(title), 0]),
      ]),
    ...chunk('data', Uint8List(rate * 2)),
  ];
  return Uint8List.fromList(chunk('RIFF', contents));
}
