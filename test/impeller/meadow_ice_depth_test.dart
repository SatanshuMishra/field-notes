import 'dart:ui';

import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Size _box = Size(1400, 640);
const Rect _farIce = Rect.fromLTRB(650, 336, 800, 352);
const int _apart = 2;
const double _flattest = 2.5;

double _flatness(Uint8List pixels, Rect area) {
  final int width = _box.width.round();
  int green(int x, int y) => pixels[(y * width + x) * 4 + 1];
  int along = 0;
  int down = 0;
  for (int y = area.top.round(); y < area.bottom - _apart; y++) {
    for (int x = area.left.round(); x < area.right - _apart; x++) {
      along += (green(x + _apart, y) - green(x, y)).abs();
      down += (green(x, y + _apart) - green(x, y)).abs();
    }
  }
  return down / along;
}

void main() {
  test('the far ice lies flat, so its plates are wide and thin', () async {
    final MeadowShot shot = await MeadowShot.open(_box);
    final Uint8List winter = await shot.take(
      season: const SeasonMoment.settled(Season.winter),
    );
    expect(_flatness(winter, _farIce), greaterThanOrEqualTo(_flattest));
  }, timeout: Timeout.none);
}
