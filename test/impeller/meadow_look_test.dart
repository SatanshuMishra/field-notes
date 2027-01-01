import 'dart:io';
import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_still.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_pixels.dart';
import '../features/garden/support/meadow_stage_harness.dart';

const double _latitude = 53.55;
const double _longitude = -113.4667;

typedef _Window = ({Size box, double ratio, TargetPlatform platform});

const Map<String, _Window> _windows = <String, _Window>{
  'desktop_1080': (
    box: Size(1920, 1080),
    ratio: 1,
    platform: TargetPlatform.macOS,
  ),
  'desktop_4k': (
    box: Size(3840, 2160),
    ratio: 1,
    platform: TargetPlatform.macOS,
  ),
  'phone': (box: Size(360, 800), ratio: 3, platform: TargetPlatform.android),
};

final Map<String, SkyScene> _times = <String, SkyScene>{
  'noon': skySceneAt(DateTime.utc(2026, 9, 28, 18), _latitude, _longitude),
  'dusk': skySceneAt(DateTime.utc(2026, 9, 29, 1), _latitude, _longitude),
  'midnight': skySceneAt(DateTime.utc(2026, 9, 29, 6), _latitude, _longitude),
};

Future<Uint8List> _pngOf(Image image) async {
  final ByteData? png = await image.toByteData(format: ImageByteFormat.png);
  return png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
}

Future<Image> _decoded(Uint8List bytes) async {
  final Codec codec = await instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

void main() {
  test('the meadow still matches its nine reference renders', () async {
    if (!ImageFilter.isShaderFilterSupported) {
      markTestSkipped('Impeller references');
      return;
    }
    final MeadowYear year = meadowLeapYear();
    final int seed = meadowSeed(meadowStageKey, 2028);
    for (final MapEntry<String, SkyScene> time in _times.entries) {
      for (final MapEntry<String, _Window> window in _windows.entries) {
        final String name = 'meadow_${time.key}_${window.key}';
        final File reference = File('test/impeller/references/$name.png');
        final Image still = await meadowStill(
          year: year,
          seed: seed,
          sky: time.value,
          morning: false,
          box: window.value.box,
          devicePixelRatio: window.value.ratio,
          platform: window.value.platform,
          growthPoint: year.limit,
        );
        try {
          if (autoUpdateGoldenFiles) {
            await reference.writeAsBytes(await _pngOf(still), flush: true);
            continue;
          }
          expect(
            reference.existsSync(),
            isTrue,
            reason: 'the reference ${reference.path} is missing',
          );
          final Image expected = await _decoded(reference.readAsBytesSync());
          try {
            expect(
              (still.width, still.height),
              (expected.width, expected.height),
              reason: name,
            );
            final List<int> worst = sortedPixelDifferences(
              await rgbaOf(still),
              await rgbaOf(expected),
            );
            final int median = percentileOf(worst, 0.5);
            final int nearlyAll = percentileOf(worst, 0.995);
            printOnFailure('$name median $median p99.5 $nearlyAll');
            expect(median, lessThanOrEqualTo(1), reason: name);
            expect(nearlyAll, lessThanOrEqualTo(6), reason: name);
          } finally {
            expected.dispose();
          }
        } finally {
          still.dispose();
        }
      }
    }
  }, timeout: Timeout.none);
}
