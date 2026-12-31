import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/scene/meadow_forest.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Size _box = Size(1280, 720);
const int _midnight = 7;
const double _tip = 10;
const double _body = 90;
const int _aside = 3;
const double _apart = 8;

void main() {
  test('the night darkens the big spruce up to its tip', () async {
    for (final int key in <int>[2026, 2040]) {
      final MeadowShot shot = await MeadowShot.open(_box, key: key);
      final MeadowOldSpruce spruce = shot.terrain.forest.oldSpruce!;
      for (final Season season in <Season>[Season.summer, Season.autumn]) {
        final Uint8List pixels = await shot.take(
          hour: _midnight,
          growthPoint: spruce.day + 1,
          season: SeasonMoment.settled(season),
        );
        int greenAt(double below) {
          final Offset at =
              shot.viewport.offset +
              Offset(spruce.x, spruce.top + below) * shot.viewport.scale;
          final int row = at.dy.round() * _box.width.round();
          return <int>[
            for (int x = -_aside; x <= _aside; x++)
              pixels[(row + at.dx.round() + x) * 4 + 1],
          ].reduce(math.max);
        }

        expect(
          (greenAt(_tip) - greenAt(_body)).abs(),
          lessThanOrEqualTo(_apart),
          reason: 'seed $key in ${season.name}',
        );
      }
    }
  }, timeout: Timeout.none);
}
