import 'dart:ui';

import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Size _box = Size(1400, 640);
const Rect _farSlope = Rect.fromLTRB(260, 110, 500, 215);
const Rect _nearSlope = Rect.fromLTRB(820, 130, 1060, 255);
const Offset _alongLedge = Offset(39, -10);
const Offset _acrossLedge = Offset(10, 39);
const double _mostStray = 0.15;
const double _mostAlong = 0.75;

typedef _Snow = bool Function(int x, int y);

int _apart(Uint8List a, Uint8List b, int at) =>
    (a[at] - b[at]).abs() +
    (a[at + 1] - b[at + 1]).abs() +
    (a[at + 2] - b[at + 2]).abs();

_Snow _snowOn(
  Uint8List now, {
  required Uint8List bare,
  required Uint8List white,
}) => (int x, int y) {
  final int at = (y * _box.width.round() + x) * 4;
  return _apart(now, white, at) < _apart(now, bare, at);
};

double _share(_Snow snow, Rect area) {
  int snowed = 0;
  int all = 0;
  for (int y = area.top.round(); y < area.bottom; y++) {
    for (int x = area.left.round(); x < area.right; x++) {
      all++;
      snowed += snow(x, y) ? 1 : 0;
    }
  }
  return snowed / all;
}

double _strayShare(_Snow snow, Rect area) {
  int stray = 0;
  int snowed = 0;
  for (int x = area.left.round(); x < area.right; x++) {
    bool rockAbove = false;
    for (int y = area.top.round(); y < area.bottom; y++) {
      if (!snow(x, y)) {
        rockAbove = true;
        continue;
      }
      snowed++;
      stray += rockAbove ? 1 : 0;
    }
  }
  return stray / snowed;
}

int _changes(_Snow snow, Rect area, Offset step) {
  int changes = 0;
  for (int y = area.top.round(); y < area.bottom; y++) {
    for (int x = area.left.round(); x < area.right; x++) {
      final bool there = snow(x + step.dx.round(), y + step.dy.round());
      changes += snow(x, y) == there ? 0 : 1;
    }
  }
  return changes;
}

void main() {
  late MeadowShot shot;
  late Uint8List autumn;
  late Uint8List winter;
  late Uint8List spring;

  setUp(() async {
    shot = await MeadowShot.open(_box);
    autumn = await shot.take(season: const SeasonMoment.settled(Season.autumn));
    winter = await shot.take(season: const SeasonMoment.settled(Season.winter));
    spring = await shot.take(season: const SeasonMoment.settled(Season.spring));
  });

  Future<_Snow> turning(Season from, Season to, double turn) async => _snowOn(
    await shot.take(
      season: SeasonMoment(season: from, next: to, turn: turn),
    ),
    bare: from == Season.winter ? spring : autumn,
    white: winter,
  );

  test('snow comes down the far mountain from its peaks, with no patches '
      'ahead of it', () async {
    final _Snow snow = await turning(Season.autumn, Season.winter, 0.5);
    expect(_share(snow, _farSlope), inInclusiveRange(0.2, 0.9));
    expect(_strayShare(snow, _farSlope), lessThanOrEqualTo(_mostStray));
  }, timeout: Timeout.none);

  test('snow on the near mountain lies along its ledges', () async {
    final _Snow snow = await turning(Season.autumn, Season.winter, 0.5);
    expect(_share(snow, _nearSlope), inInclusiveRange(0.2, 0.9));
    expect(
      _changes(snow, _nearSlope, _alongLedge),
      lessThanOrEqualTo(_mostAlong * _changes(snow, _nearSlope, _acrossLedge)),
    );
  }, timeout: Timeout.none);

  test('spring melts the mountains from the foot up', () async {
    final _Snow snow = await turning(Season.winter, Season.spring, 0.45);
    final double middle = _farSlope.center.dy;
    final double high = _share(
      snow,
      Rect.fromLTRB(_farSlope.left, _farSlope.top, _farSlope.right, middle),
    );
    final double low = _share(
      snow,
      Rect.fromLTRB(_farSlope.left, middle, _farSlope.right, _farSlope.bottom),
    );
    expect(high, greaterThan(0.8));
    expect(low, lessThan(high - 0.2));
  }, timeout: Timeout.none);
}
