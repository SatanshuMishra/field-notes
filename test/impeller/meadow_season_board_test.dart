import 'dart:ui';

import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Size _box = Size(1280, 720);
const int _noon = 18;
const int _midnight = 7;
const int _furthest = 30;

enum _Place {
  sky(Rect.fromLTRB(560, 20, 760, 60)),
  rock(Rect.fromLTRB(900, 190, 1040, 250)),
  forest(Rect.fromLTRB(150, 300, 280, 330)),
  spruce(Rect.fromLTRB(1130, 380, 1230, 440)),
  ground(Rect.fromLTRB(800, 620, 1200, 700)),
  lake(Rect.fromLTRB(240, 376, 400, 392));

  const _Place(this.area);

  final Rect area;
}

typedef _Board = ({
  Season season,
  int hour,
  Map<_Place, (int, int, int)> colours,
});

const List<_Board> _boards = <_Board>[
  (
    season: Season.winter,
    hour: _noon,
    colours: <_Place, (int, int, int)>{
      _Place.sky: (202, 215, 224),
      _Place.rock: (225, 223, 230),
      _Place.forest: (62, 79, 77),
      _Place.spruce: (59, 88, 77),
      _Place.ground: (201, 207, 217),
      _Place.lake: (184, 205, 216),
    },
  ),
  (
    season: Season.winter,
    hour: _midnight,
    colours: <_Place, (int, int, int)>{
      _Place.sky: (23, 27, 52),
      _Place.rock: (82, 86, 122),
      _Place.forest: (31, 42, 64),
      _Place.spruce: (31, 45, 64),
      _Place.ground: (80, 86, 111),
      _Place.lake: (92, 106, 130),
    },
  ),
  (
    season: Season.autumn,
    hour: _noon,
    colours: <_Place, (int, int, int)>{
      _Place.sky: (210, 219, 215),
      _Place.rock: (180, 146, 125),
      _Place.forest: (62, 86, 77),
      _Place.spruce: (55, 88, 70),
      _Place.ground: (149, 141, 95),
      _Place.lake: (113, 137, 133),
    },
  ),
  (
    season: Season.spring,
    hour: _noon,
    colours: <_Place, (int, int, int)>{
      _Place.sky: (206, 220, 223),
      _Place.rock: (179, 145, 127),
      _Place.forest: (68, 97, 81),
      _Place.spruce: (59, 96, 72),
      _Place.ground: (141, 148, 85),
      _Place.lake: (96, 142, 138),
    },
  ),
];

int _median(Uint8List pixels, Rect area, int channel) {
  final List<int> values = <int>[
    for (int y = area.top.round(); y < area.bottom; y++)
      for (int x = area.left.round(); x < area.right; x++)
        pixels[(y * _box.width.round() + x) * 4 + channel],
  ]..sort();
  return values[values.length ~/ 2];
}

void main() {
  test('every season keeps the colours of its approved board', () async {
    final MeadowShot shot = await MeadowShot.open(_box);
    for (final _Board board in _boards) {
      final Uint8List pixels = await shot.take(
        hour: board.hour,
        season: SeasonMoment.settled(board.season),
      );
      for (final MapEntry<_Place, (int, int, int)> wanted
          in board.colours.entries) {
        final (int red, int green, int blue) = wanted.value;
        for (final (int channel, int colour) in <int>[
          red,
          green,
          blue,
        ].indexed) {
          expect(
            _median(pixels, wanted.key.area, channel),
            closeTo(colour, _furthest),
            reason:
                '${board.season.name} at ${board.hour}, '
                '${wanted.key.name}, channel $channel',
          );
        }
      }
    }
  }, timeout: Timeout.none);
}
