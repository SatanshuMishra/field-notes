import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Size _box = Size(1280, 720);
const int _widest = 38;
const int _apart = 5;
const double _golder = 12;

void main() {
  test('no gold line crosses the mountains where their facets end', () async {
    final int width = _box.width.round();
    for (final int key in <int>[2031, 2033, 2043, 2044]) {
      final MeadowShot shot = await MeadowShot.open(_box, key: key);
      final Uint8List pixels = await shot.take(
        season: const SeasonMoment.settled(Season.autumn),
      );
      double gold(int x, int y) {
        final int at = (y * width + x) * 4;
        return (pixels[at] + pixels[at + 1]) / 2 - pixels[at + 2];
      }

      final int foot =
          (shot.terrain.mountains.highFacets.shadeBottom * shot.viewport.scale +
                  shot.viewport.offset.dy)
              .floor();
      for (int y = foot - 3; y <= foot + 3; y++) {
        int line = 0;
        for (int x = 0; x < width; x++) {
          line +=
              gold(x, y) - gold(x, y - _apart) > _golder &&
                  gold(x, y) - gold(x, y + _apart) > _golder
              ? 1
              : 0;
        }
        expect(line, lessThanOrEqualTo(_widest), reason: 'seed $key, row $y');
      }
    }
  }, timeout: Timeout.none);
}
