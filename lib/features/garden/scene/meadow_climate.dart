import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_random.dart';

const double meadowFarBase = 246;
const double meadowHighBase = 258;
const double meadowMassifBase = 288;

const double _farScale = 0.5;
const double _highScale = 0.7;
const double _massifScale = 1;
const double _highCeiling = 40;

const List<(double, double)> _snowElevations = <(double, double)>[
  (0, 66),
  (0.15, 104),
  (0.5, 150),
  (0.8, 178),
  (1, 218),
];

double meadowLerp(double a, double b, double t) => a + (b - a) * t;

double meadowClamp(double v, double low, double high) =>
    math.max(low, math.min(high, v));

double meadowSmoothstep(double from, double to, double v) {
  final double t = meadowClamp((v - from) / (to - from), 0, 1);
  return t * t * (3 - 2 * t);
}

double meadowRoundHalfUp(double v) {
  final double floor = v.floorToDouble();
  return v - floor >= 0.5 ? floor + 1 : floor;
}

double meadowTenth(double v) => meadowRoundHalfUp(v * 10) / 10;

double meadowSnowElevation(double temperature) {
  for (int i = 1; i < _snowElevations.length; i++) {
    final (double, double) from = _snowElevations[i - 1];
    final (double, double) to = _snowElevations[i];
    if (temperature <= to.$1) {
      return meadowLerp(
        from.$2,
        to.$2,
        meadowSmoothstep(from.$1, to.$1, temperature),
      );
    }
  }
  return _snowElevations.last.$2;
}

enum MeadowComposition { frontWall, valleyOpening, shoulder, lowFoothills }

class MeadowClimate {
  const MeadowClimate({
    required this.temperature,
    required this.moisture,
    required this.composition,
    required this.snowElevation,
    required this.snowlineFar,
    required this.snowlineHigh,
    required this.snowlineMassif,
  });

  factory MeadowClimate.of({
    required double temperature,
    required double moisture,
    required MeadowComposition composition,
  }) {
    final double elevation = meadowSnowElevation(temperature);
    return MeadowClimate(
      temperature: temperature,
      moisture: moisture,
      composition: composition,
      snowElevation: elevation,
      snowlineFar: meadowFarBase - elevation * _farScale,
      snowlineHigh: meadowHighBase - elevation * _highScale,
      snowlineMassif: meadowMassifBase - elevation * _massifScale,
    );
  }

  final double temperature;
  final double moisture;
  final MeadowComposition composition;
  final double snowElevation;
  final double snowlineFar;
  final double snowlineHigh;
  final double snowlineMassif;
}

class MeadowComposer {
  const MeadowComposer._({
    required this.composition,
    required this.high,
    required this.level,
    this.low = 0,
    this.centre = 0,
    this.spread = 1,
    this.from = 0,
    this.to = 1,
    this.flip = false,
    this.phase = 0,
  });

  factory MeadowComposer.draw(MeadowRandom random) {
    final double u = random.next();
    if (u < 0.24) {
      final double level = meadowLerp(0.86, 1, random.next());
      return MeadowComposer._(
        composition: MeadowComposition.frontWall,
        level: level,
        high: meadowLerp(0.98, 1.06, random.next()),
      );
    }
    if (u < 0.52) {
      final double depth = meadowLerp(0.34, 0.6, random.next());
      final double centre = meadowLerp(300, 1100, random.next());
      final double spread = meadowLerp(170, 320, random.next());
      return MeadowComposer._(
        composition: MeadowComposition.valleyOpening,
        level: depth,
        centre: centre,
        spread: spread,
        high: meadowLerp(1.04, 1.18, random.next()),
      );
    }
    if (u < 0.78) {
      final double low = meadowLerp(0.48, 0.66, random.next());
      final double level = meadowLerp(0.92, 1.02, random.next());
      final double from = meadowLerp(250, 650, random.next());
      final double to = from + meadowLerp(300, 600, random.next());
      final bool flip = random.next() < 0.5;
      return MeadowComposer._(
        composition: MeadowComposition.shoulder,
        low: low,
        level: level,
        from: from,
        to: to,
        flip: flip,
        high: meadowLerp(1.02, 1.14, random.next()),
      );
    }
    final double level = meadowLerp(0.5, 0.64, random.next());
    final double phase = random.next() * 6.28;
    return MeadowComposer._(
      composition: MeadowComposition.lowFoothills,
      level: level,
      phase: phase,
      high: meadowLerp(1.12, 1.28, random.next()),
    );
  }

  final MeadowComposition composition;
  final double high;
  final double level;
  final double low;
  final double centre;
  final double spread;
  final double from;
  final double to;
  final bool flip;
  final double phase;

  double massifAt(double x) => switch (composition) {
    MeadowComposition.frontWall => level,
    MeadowComposition.valleyOpening => () {
      final double d = (x - centre) / spread;
      return 1 - level * math.exp(-(d * d));
    }(),
    MeadowComposition.shoulder => meadowLerp(
      low,
      level,
      meadowSmoothstep(from, to, flip ? 1400 - x : x),
    ),
    MeadowComposition.lowFoothills => level + 0.06 * math.sin(x / 260 + phase),
  };

  double highScaleFor(double highTop) => math.min(
    high,
    (meadowHighBase - _highCeiling) / (meadowHighBase - highTop),
  );
}

class MeadowWarp {
  const MeadowWarp.massif(this.composer) : base = meadowMassifBase, scale = 1;

  const MeadowWarp.high(this.scale) : base = meadowHighBase, composer = null;

  final double base;
  final double scale;
  final MeadowComposer? composer;

  double scaleAt(double x) => composer?.massifAt(x) ?? scale;

  Offset apply(double x, double y) =>
      y < base ? Offset(x, base - (base - y) * scaleAt(x)) : Offset(x, y);
}
