import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

const int _approvedYear = 2026;
const List<double> _xs = <double>[100, 300, 500, 700, 900, 1100, 1300];

typedef _ApprovedSnow = ({
  MeadowComposition composition,
  List<double> massifRidge,
  List<double> massifEdge,
  List<double> highRidge,
  List<double> highEdge,
  List<double> farEdge,
});

const Map<int, _ApprovedSnow> _approved = <int, _ApprovedSnow>{
  1: (
    composition: MeadowComposition.frontWall,
    massifRidge: <double>[
      152.29,
      123.85,
      155.21,
      158.21,
      167.04,
      207.43,
      281.69,
    ],
    massifEdge: <double>[144.67, 148.92, 154.51, 141.5, 140.13, 144.01, 143.6],
    highRidge: <double>[211.84, 256.79, 149.01, 219.53, 237.74, 237.62, 172.77],
    highEdge: <double>[155.13, 153.85, 149.79, 162.83, 162.43, 168.9, 158.43],
    farEdge: <double>[177.49, 177.29, 178.31, 174.81, 176.97, 178.25, 173.21],
  ),
  4: (
    composition: MeadowComposition.valleyOpening,
    massifRidge: <double>[273.1, 273.9, 233.05, 201.15, 196.36, 155.8, 202.35],
    massifEdge: <double>[
      171.05,
      179.02,
      165.01,
      166.63,
      171.82,
      166.91,
      174.07,
    ],
    highRidge: <double>[128.71, 73.84, 97.3, 133.34, 225.97, 225.24, 247.8],
    highEdge: <double>[197.7, 155.21, 186.18, 178.41, 176.18, 173.87, 169.78],
    farEdge: <double>[187.38, 191.89, 204.52, 186.02, 184.83, 187.12, 188.49],
  ),
  0: (
    composition: MeadowComposition.shoulder,
    massifRidge: <double>[
      204.39,
      203.17,
      231.87,
      252.41,
      260.38,
      248.08,
      273.17,
    ],
    massifEdge: <double>[
      148.07,
      145.93,
      150.14,
      145.47,
      151.76,
      161.28,
      144.31,
    ],
    highRidge: <double>[201.24, 140.4, 155.88, 191.63, 190.88, 89.58, 90.56],
    highEdge: <double>[157.39, 160, 158.5, 160.39, 155.89, 176.32, 157.07],
    farEdge: <double>[176.74, 181.77, 177.45, 176.8, 171.77, 173.82, 188.78],
  ),
  8: (
    composition: MeadowComposition.lowFoothills,
    massifRidge: <double>[
      282.26,
      282.6,
      256.08,
      230.82,
      189.87,
      206.78,
      244.22,
    ],
    massifEdge: <double>[219.36, 217.99, 214.74, 212.7, 212.96, 218.23, 219.83],
    highRidge: <double>[101.19, 223.13, 257.14, 237.2, 222.85, 231.1, 201.78],
    highEdge: <double>[219, 202.7, 208.83, 207.02, 216.03, 215.33, 203.26],
    farEdge: <double>[208.89, 215.43, 208.07, 203.33, 209.76, 207.32, 209.11],
  ),
};

void main() {
  test('the snow follows the approved snowline in four compositions', () {
    final MeadowYear year = MeadowYear.build(
      days: const <Day>[],
      entryCounts: const <String, int>{},
      year: _approvedYear,
      today: DateTime(_approvedYear + 1, 3, 1),
    );
    for (final MapEntry<int, _ApprovedSnow> entry in _approved.entries) {
      final MeadowTerrain terrain = buildMeadowTerrain(
        seed: meadowSeed((entry.key + 1) * 7919, _approvedYear),
        year: year,
      );
      final MeadowMountains mountains = terrain.mountains;
      final _ApprovedSnow expected = entry.value;
      expect(terrain.climate.composition, expected.composition);
      final Map<String, (double Function(double), List<double>)> lines =
          <String, (double Function(double), List<double>)>{
            'massif ridge': (mountains.massif.ridgeAt, expected.massifRidge),
            'massif edge': (mountains.snow.massif.edgeAt, expected.massifEdge),
            'high ridge': (mountains.high.ridgeAt, expected.highRidge),
            'high edge': (mountains.snow.high.edgeAt, expected.highEdge),
            'far edge': (mountains.snow.far.edgeAt, expected.farEdge),
          };
      for (final MapEntry<String, (double Function(double), List<double>)> line
          in lines.entries) {
        for (int i = 0; i < _xs.length; i++) {
          expect(
            line.value.$1(_xs[i]),
            closeTo(line.value.$2[i], 0.02),
            reason: 'key ${entry.key} ${line.key} at ${_xs[i]}',
          );
        }
      }
    }
  });
}
