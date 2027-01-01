import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/scene/meadow_mountains.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Size _box = Size(1280, 720);
const SeasonMoment _winter = SeasonMoment.settled(Season.winter);
const double _capBelow = 6;
const double _rockBelow = 45;
const double _darkest = 4;
const Rect _wood = Rect.fromLTRB(120, 280, 330, 358);
const double _rim = 25;
const int _fewestRims = 650;

double _luma(Uint8List pixels, int x, int y) {
  final int at = (y * _box.width.round() + x) * 4;
  return pixels[at] * 0.299 + pixels[at + 1] * 0.587 + pixels[at + 2] * 0.114;
}

void main() {
  test('on a winter night the near range is no darker at its caps', () async {
    final MeadowShot shot = await MeadowShot.open(_box, key: 2035);
    final Uint8List pixels = await shot.take(hour: 7, season: _winter);
    final MeadowMountains mountains = shot.terrain.mountains;
    final List<double> lifts = <double>[
      for (final Offset point in mountains.massif.ridge)
        if (shot.viewport.offset.dx + point.dx * shot.viewport.scale
            case final double x when x > 0 && x < 500)
          _luma(
                pixels,
                x.round(),
                (shot.viewport.offset.dy +
                        (point.dy + _capBelow) * shot.viewport.scale)
                    .round(),
              ) -
              _luma(
                pixels,
                x.round(),
                (shot.viewport.offset.dy +
                        (point.dy + _rockBelow) * shot.viewport.scale)
                    .round(),
              ),
    ]..sort();
    expect(lifts, isNotEmpty);
    expect(lifts[lifts.length ~/ 4], greaterThan(-_darkest));
  }, timeout: Timeout.none);

  test('snow edges the trees all through the winter wood', () async {
    final MeadowShot shot = await MeadowShot.open(_box);
    final Uint8List pixels = await shot.take(season: _winter);
    int rims = 0;
    for (int y = _wood.top.round() + 1; y < _wood.bottom; y++) {
      for (int x = _wood.left.round(); x < _wood.right; x++) {
        final double step = _luma(pixels, x, y) - _luma(pixels, x, y - 1);
        rims += step.abs() > _rim ? 1 : 0;
      }
    }
    expect(rims, greaterThan(_fewestRims));
  }, timeout: Timeout.none);
}
