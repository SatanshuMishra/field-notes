import 'package:field_notes/features/garden/engine/meadow_item_lights.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../impeller/support/meadow_shot.dart';

const int _parts = 8;

MeadowItemLight _at(int hour) {
  final MeadowPalette palette = MeadowPalette.from(
    sky: meadowHour(hour),
    morning: false,
    heavyShare: 0,
  );
  return (
    palette: palette,
    light: MeadowLight(
      palette: palette,
      now: 0,
      landTop: 0,
      land: (Offset at) => 1,
    ),
    turn: MeadowSeasonTurn(const SeasonMoment.settled(Season.summer)),
  );
}

int _litBy(MeadowItemLights lights, MeadowItemLight lit) => <int>[
  for (int part = 0; part < _parts; part++)
    if (identical(lights.of(part), lit)) part,
].length;

void main() {
  test('eased plants take a new light a quarter of them a frame', () {
    final MeadowItemLight noon = _at(18);
    final MeadowItemLight dusk = _at(1);
    final MeadowItemLights lights = MeadowItemLights()..take(noon, eased: true);
    expect(_litBy(lights, noon), _parts);
    final List<int> lit = <int>[];
    for (int frame = 0; frame < 4; frame++) {
      lights.take(dusk, eased: true);
      lit.add(_litBy(lights, dusk));
    }
    expect(lit, <int>[2, 4, 6, 8]);
  });

  test('plants that are not eased all take a new light at once', () {
    final MeadowItemLight dusk = _at(1);
    final MeadowItemLights lights = MeadowItemLights()
      ..take(_at(18), eased: false)
      ..take(dusk, eased: false);
    expect(_litBy(lights, dusk), _parts);
  });
}
