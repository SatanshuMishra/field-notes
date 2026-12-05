import 'dart:isolate';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

const int _approvedYear = 2026;

MeadowYear _year() => MeadowYear.build(
  days: const <Day>[],
  entryCounts: const <String, int>{},
  year: _approvedYear,
  today: DateTime(_approvedYear + 1, 3, 1),
);

int _approvedSeed(int key) => meadowSeed((key + 1) * 7919, _approvedYear);

MeadowTerrain _meadow(int key, MeadowYear year) =>
    buildMeadowTerrain(seed: _approvedSeed(key), year: year);

typedef _Approved = (
  double temperature,
  double moisture,
  MeadowComposition composition,
  double far,
  double high,
  double massif,
);

const List<_Approved> _approved = <_Approved>[
  (
    0.388342,
    0.690645,
    MeadowComposition.shoulder,
    176.5289,
    160.7405,
    149.0579,
  ),
  (
    0.411363,
    0.654469,
    MeadowComposition.frontWall,
    174.6781,
    158.1494,
    145.3563,
  ),
  (
    0.447623,
    0.38976,
    MeadowComposition.frontWall,
    172.3911,
    154.9475,
    140.7822,
  ),
  (0.571003, 0.454937, MeadowComposition.shoulder, 169.0186, 150.226, 134.0371),
  (
    0.282069,
    0.785291,
    MeadowComposition.valleyOpening,
    186.6469,
    174.9056,
    169.2937,
  ),
  (
    0.604567,
    0.843777,
    MeadowComposition.shoulder,
    167.0831,
    147.5163,
    130.1661,
  ),
  (0.495472, 0.165746, MeadowComposition.shoulder, 171.0114, 153.016, 138.0229),
  (
    0.382822,
    0.823202,
    MeadowComposition.frontWall,
    177.0078,
    161.411,
    150.0157,
  ),
  (
    0.041464,
    0.462258,
    MeadowComposition.lowFoothills,
    209.4472,
    206.826,
    214.8943,
  ),
  (
    0.290172,
    0.180936,
    MeadowComposition.frontWall,
    185.8877,
    173.8428,
    167.7755,
  ),
  (0.216789, 0.903894, MeadowComposition.shoulder, 191.807, 182.1298, 179.6141),
  (
    0.87596,
    0.01937,
    MeadowComposition.lowFoothills,
    150.5365,
    124.3511,
    97.073,
  ),
];

List<Object> _climateOf(MeadowTerrain terrain) => <Object>[
  terrain.climate.temperature,
  terrain.climate.moisture,
  terrain.climate.composition,
  terrain.climate.snowlineFar,
  terrain.climate.snowlineHigh,
  terrain.climate.snowlineMassif,
  for (final double x in const <double>[100, 700, 1300]) ...<double>[
    terrain.mountains.snow.massif.edgeAt(x),
    terrain.mountains.snow.high.edgeAt(x),
  ],
];

void main() {
  test('twelve meadows get the approved climate and composition', () {
    final MeadowYear year = _year();
    for (int key = 0; key < _approved.length; key++) {
      final MeadowClimate climate = _meadow(key, year).climate;
      final _Approved expected = _approved[key];
      expect(climate.temperature, closeTo(expected.$1, 1e-6), reason: '$key');
      expect(climate.moisture, closeTo(expected.$2, 1e-6), reason: '$key');
      expect(climate.composition, expected.$3, reason: '$key');
      expect(climate.snowlineFar, closeTo(expected.$4, 1e-3), reason: '$key');
      expect(climate.snowlineHigh, closeTo(expected.$5, 1e-3), reason: '$key');
      expect(
        climate.snowlineMassif,
        closeTo(expected.$6, 1e-3),
        reason: '$key',
      );
    }
  });

  test('each composition comes up about one meadow in four', () {
    final MeadowYear year = _year();
    final Map<MeadowComposition, int> counts = <MeadowComposition, int>{
      for (final MeadowComposition c in MeadowComposition.values) c: 0,
    };
    for (int key = 0; key < 400; key++) {
      final MeadowComposition c = _meadow(key, year).climate.composition;
      counts[c] = counts[c]! + 1;
    }
    for (final MeadowComposition c in MeadowComposition.values) {
      expect(counts[c], inInclusiveRange(70, 130), reason: c.name);
    }
  });

  test('the same seed always gives the same climate', () async {
    final MeadowYear year = _year();
    final List<Object> first = _climateOf(_meadow(4, year));
    final List<Object> again = _climateOf(_meadow(4, year));
    final List<Object> sent = await Isolate.run(
      () => _climateOf(_meadow(4, _year())),
    );
    expect(again, first);
    expect(sent, first);
  });
}
