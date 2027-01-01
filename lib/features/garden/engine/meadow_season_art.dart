import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/foundation.dart';

const int meadowSeasonSteps = 16;
const int meadowSeasonTableLength = meadowSeasonSteps + 1;
const int meadowSeasonTableSlots = 5;
const int meadowSprucePart = 1;
const int meadowGrassPart = 1000;
const int meadowSlabPart = 2000;
const int meadowSlabStride = 100;
const int meadowBloomPart = 10000;
const int meadowFallingPart = 20000;
const int meadowGoldenPart = 30000;

const double _lumaRed = 0.299;
const double _lumaGreen = 0.587;
const double _lumaBlue = 0.114;
const double _fullNight = 0.66;

@immutable
class MeadowSeasonShift {
  const MeadowSeasonShift(this.rows);

  static const MeadowSeasonShift identity = MeadowSeasonShift(<double>[
    1, 0, 0, 0, //
    0, 1, 0, 0, //
    0, 0, 1, 0, //
  ]);

  final List<double> rows;

  bool get isIdentity => listEquals(rows, identity.rows);

  MeadowSeasonShift then(MeadowSeasonShift next) {
    final List<double> a = rows;
    final List<double> b = next.rows;
    return MeadowSeasonShift(
      List<double>.unmodifiable(<double>[
        for (int row = 0; row < 3; row++)
          for (int column = 0; column < 4; column++)
            b[row * 4] * a[column] +
                b[row * 4 + 1] * a[4 + column] +
                b[row * 4 + 2] * a[8 + column] +
                (column == 3 ? b[row * 4 + 3] : 0),
      ]),
    );
  }

  MeadowSeasonShift lerp(MeadowSeasonShift to, double t) => t <= 0
      ? this
      : t >= 1
      ? to
      : MeadowSeasonShift(
          List<double>.unmodifiable(<double>[
            for (int i = 0; i < 12; i++) rows[i] + (to.rows[i] - rows[i]) * t,
          ]),
        );

  Color apply(Color colour) {
    double channel(int row) =>
        (rows[row * 4] * colour.r +
                rows[row * 4 + 1] * colour.g +
                rows[row * 4 + 2] * colour.b +
                rows[row * 4 + 3])
            .clamp(0.0, 1.0);
    return Color.from(
      alpha: colour.a,
      red: channel(0),
      green: channel(1),
      blue: channel(2),
    );
  }

  ColorFilter get filter => ColorFilter.matrix(<double>[
    for (int row = 0; row < 3; row++) ...<double>[
      rows[row * 4],
      rows[row * 4 + 1],
      rows[row * 4 + 2],
      0,
      rows[row * 4 + 3] * 255,
    ],
    0,
    0,
    0,
    1,
    0,
  ]);

  static MeadowSeasonShift gain(double by, {double lift = 0}) =>
      MeadowSeasonShift(<double>[
        by, 0, 0, lift, //
        0, by, 0, lift, //
        0, 0, by, lift, //
      ]);

  static MeadowSeasonShift channels(double red, double green, double blue) =>
      MeadowSeasonShift(<double>[
        red, 0, 0, 0, //
        0, green, 0, 0, //
        0, 0, blue, 0, //
      ]);

  static MeadowSeasonShift saturation(double amount) {
    final double rest = 1 - amount;
    return MeadowSeasonShift(<double>[
      _lumaRed * rest + amount, _lumaGreen * rest, _lumaBlue * rest, 0, //
      _lumaRed * rest, _lumaGreen * rest + amount, _lumaBlue * rest, 0, //
      _lumaRed * rest, _lumaGreen * rest, _lumaBlue * rest + amount, 0, //
    ]);
  }

  static MeadowSeasonShift toward(Color colour, double share) {
    final double luma =
        _lumaRed * colour.r + _lumaGreen * colour.g + _lumaBlue * colour.b;
    final double keep = 1 - share;
    double weight(double target, int column, int row) {
      final double own = column == row ? keep : 0;
      final double luminance = switch (column) {
        0 => _lumaRed,
        1 => _lumaGreen,
        _ => _lumaBlue,
      };
      return own + share * target / luma * luminance;
    }

    final List<double> targets = <double>[colour.r, colour.g, colour.b];
    return MeadowSeasonShift(<double>[
      for (int row = 0; row < 3; row++) ...<double>[
        weight(targets[row], 0, row),
        weight(targets[row], 1, row),
        weight(targets[row], 2, row),
        0,
      ],
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is MeadowSeasonShift && listEquals(other.rows, rows);

  @override
  int get hashCode => Object.hashAll(rows);
}

@immutable
class MeadowSeasonLook {
  const MeadowSeasonLook({
    required this.ground,
    required this.grass,
    required this.foliage,
    required this.rock,
    required this.lake,
    required this.sky,
    required this.falls,
    this.grassOpacity = 1,
    this.groundSnow = 0,
    this.rockSnow = 0,
    this.rockSnowLine = 0,
    this.restingSnow = 0,
    this.ice = 0,
    this.forestGold = 0,
    this.fog = 1,
  });

  final MeadowSeasonShift ground;
  final MeadowSeasonShift grass;
  final MeadowSeasonShift foliage;
  final MeadowSeasonShift rock;
  final MeadowSeasonShift lake;
  final MeadowSeasonShift sky;
  final MeadowSeasonShift falls;
  final double grassOpacity;
  final double groundSnow;
  final double rockSnow;
  final double rockSnowLine;
  final double restingSnow;
  final double ice;
  final double forestGold;
  final double fog;
}

const Color meadowSnowLight = Color.fromRGBO(244, 247, 252, 1);
const Color meadowSnowShade = Color.fromRGBO(196, 208, 226, 1);
const Color meadowIceCrack = Color.fromRGBO(250, 252, 255, 0.7);

final MeadowSeasonLook _summer = MeadowSeasonLook(
  ground: MeadowSeasonShift.identity,
  grass: MeadowSeasonShift.identity,
  foliage: MeadowSeasonShift.identity,
  rock: MeadowSeasonShift.identity,
  lake: MeadowSeasonShift.identity,
  sky: MeadowSeasonShift.identity,
  falls: MeadowSeasonShift.identity,
);

final MeadowSeasonLook _spring = MeadowSeasonLook(
  ground: MeadowSeasonShift.saturation(1.1)
      .then(MeadowSeasonShift.channels(0.99, 1.05, 0.97))
      .then(MeadowSeasonShift.gain(1.04, lift: 0.015)),
  grass: MeadowSeasonShift.saturation(1.1)
      .then(MeadowSeasonShift.channels(0.98, 1.06, 0.96))
      .then(MeadowSeasonShift.gain(1.04, lift: 0.015)),
  foliage: MeadowSeasonShift.channels(
    1.04,
    1.12,
    0.92,
  ).then(MeadowSeasonShift.gain(1.06, lift: 0.02)),
  rock: MeadowSeasonShift.gain(1.03, lift: 0.01),
  lake: MeadowSeasonShift.gain(1.04, lift: 0.01),
  sky: MeadowSeasonShift.toward(
    const Color.fromRGBO(150, 192, 238, 1),
    0.16,
  ).then(MeadowSeasonShift.gain(1.02)),
  falls: MeadowSeasonShift.gain(1.06, lift: 0.03),
  rockSnow: 0.45,
  rockSnowLine: 0.3,
  fog: 0.9,
);

final MeadowSeasonLook _autumn = MeadowSeasonLook(
  ground: const MeadowSeasonShift(<double>[
    -0.084, 1.266, -0.105, -0.041, //
    -0.097, 0.931, 0.190, 0.021, //
    -0.189, 0.523, 0.804, -0.092, //
  ]),
  grass: const MeadowSeasonShift(<double>[
    -0.395, 1.331, 0.211, 0.001, //
    -0.145, 0.978, 0.248, 0.015, //
    -0.717, 0.658, 1.238, -0.009, //
  ]),
  foliage: const MeadowSeasonShift(<double>[
    1.041, 0.451, -0.443, -0.039, //
    -0.062, 0.393, 0.642, 0.032, //
    -0.089, -0.755, 1.738, 0.067, //
  ]),
  rock: MeadowSeasonShift.toward(const Color.fromRGBO(170, 150, 130, 1), 0.12),
  lake: const MeadowSeasonShift(<double>[
    0.693, 0.099, 0.071, 0.062, //
    0.087, 0.809, -0.018, 0.048, //
    0.011, 0.162, 0.705, 0.030, //
  ]),
  sky: MeadowSeasonShift.toward(const Color.fromRGBO(238, 206, 160, 1), 0.18),
  falls: MeadowSeasonShift.saturation(0.85),
  forestGold: 0.95,
  fog: 1.45,
);

final MeadowSeasonLook _winter = MeadowSeasonLook(
  ground: MeadowSeasonShift.saturation(
    0.45,
  ).then(MeadowSeasonShift.toward(const Color.fromRGBO(150, 140, 122, 1), 0.3)),
  grass: const MeadowSeasonShift(<double>[
    0.146, 0.426, -0.025, 0.394, //
    0.045, 0.512, -0.024, 0.370, //
    0.042, 0.386, 0.077, 0.266, //
  ]),
  foliage: const MeadowSeasonShift(<double>[
    1.094, 0.901, -0.885, -0.075, //
    0.250, 1.566, -0.735, -0.058, //
    0.250, 1.791, -0.929, -0.118, //
  ]),
  rock: MeadowSeasonShift.saturation(0.6),
  lake: const MeadowSeasonShift(<double>[
    0.075, 0.462, 0.005, 0.455, //
    -0.043, 0.462, 0.004, 0.584, //
    -0.031, 0.219, 0.139, 0.678, //
  ]),
  sky: const MeadowSeasonShift(<double>[
    0.5, 0, 0, 0.384, //
    0, 0.5, 0, 0.414, //
    0, 0, 0.5, 0.447, //
  ]),
  falls: MeadowSeasonShift.toward(const Color.fromRGBO(214, 232, 244, 1), 0.55),
  grassOpacity: 0.4,
  groundSnow: 1,
  rockSnow: 1,
  rockSnowLine: 1,
  restingSnow: 1,
  ice: 1,
  fog: 1.1,
);

MeadowSeasonLook meadowSeasonLook(Season season) => switch (season) {
  Season.spring => _spring,
  Season.summer => _summer,
  Season.autumn => _autumn,
  Season.winter => _winter,
};

bool meadowSeasonIsPlain(SeasonMoment moment) =>
    moment.isSettled && moment.season == Season.summer;

double meadowNightfall(MeadowPalette palette) =>
    (palette.overlayAlpha / _fullNight).clamp(0.0, 1.0);

double _between(double from, double to, double t) => from + (to - from) * t;

@immutable
class MeadowSeasonTurn {
  MeadowSeasonTurn(this.moment)
    : from = meadowSeasonLook(moment.season),
      to = meadowSeasonLook(moment.next);

  final SeasonMoment moment;
  final MeadowSeasonLook from;
  final MeadowSeasonLook to;

  bool get isPlain => meadowSeasonIsPlain(moment);

  double get air => moment.isSettled ? 0 : moment.turn;

  double progress(double order, SeasonChannel channel) =>
      turnProgress(moment, order, channel: channel);

  List<double> table(SeasonChannel channel) =>
      List<double>.unmodifiable(<double>[
        for (int i = 0; i <= meadowSeasonSteps; i++)
          progress(i / meadowSeasonSteps, channel),
      ]);

  MeadowSeasonShift grassAt(double order) =>
      from.grass.lerp(to.grass, progress(order, SeasonChannel.ground));

  double grassOpacityAt(double order) => _between(
    from.grassOpacity,
    to.grassOpacity,
    progress(order, SeasonChannel.ground),
  );

  MeadowSeasonShift foliageAt(double order) =>
      from.foliage.lerp(to.foliage, progress(order, SeasonChannel.foliage));

  double restingSnowAt(double order) => _between(
    from.restingSnow,
    to.restingSnow,
    progress(order, SeasonChannel.snow),
  );

  MeadowPalette palette(MeadowPalette palette) {
    if (isPlain) {
      return palette;
    }
    final double t = air;
    final MeadowSeasonShift sky = from.sky
        .lerp(to.sky, t)
        .lerp(MeadowSeasonShift.identity, meadowNightfall(palette));
    final MeadowSeasonShift falls = from.falls.lerp(to.falls, t);
    final double fog = _between(from.fog, to.fog, t);
    Color atmosphere(Color colour) => sky.apply(colour);
    return MeadowPalette(
      skyTop: atmosphere(palette.skyTop),
      skyMiddle: atmosphere(palette.skyMiddle),
      skyHorizon: atmosphere(palette.skyHorizon),
      warmGlowColour: atmosphere(palette.warmGlowColour),
      warmGlowCentre: palette.warmGlowCentre,
      sunColour: palette.sunColour,
      sunPosition: palette.sunPosition,
      moonPosition: palette.moonPosition,
      moonOpacity: palette.moonOpacity,
      moonGlowColour: palette.moonGlowColour,
      moonShadeOffset: palette.moonShadeOffset,
      moonShadeColour: palette.moonShadeColour,
      starsOpacity: palette.starsOpacity,
      milkyOpacity: palette.milkyOpacity,
      raysOpacity: palette.raysOpacity,
      raysGlowAlpha: palette.raysGlowAlpha,
      m0: palette.m0,
      m0b: palette.m0b,
      m1t: palette.m1t,
      m1b: palette.m1b,
      m1d: palette.m1d,
      r1: palette.r1,
      r2: palette.r2,
      rS: palette.rS,
      rL: palette.rL,
      scr: palette.scr,
      fo1: palette.fo1,
      fo2: palette.fo2,
      fo3: palette.fo3,
      wf: falls.apply(palette.wf),
      wfHi: falls.apply(palette.wfHi),
      snow: palette.snow,
      lit: palette.lit,
      shade: palette.shade,
      litL: palette.litL,
      litR: palette.litR,
      shL: palette.shL,
      shR: palette.shR,
      fog: atmosphere(palette.fog),
      fogV: (palette.fogV * fog).clamp(0.0, 1.0),
      fogL: (palette.fogL * fog).clamp(0.0, 1.0),
      fogP: (palette.fogP * fog).clamp(0.0, 1.0),
      hz: atmosphere(palette.hz),
      lk1: palette.lk1,
      lk2: palette.lk2,
      lkHi: palette.lkHi,
      st2: palette.st2,
      wDeep: palette.wDeep,
      wSh: palette.wSh,
      flowC: palette.flowC,
      flowO: palette.flowO,
      glintC: palette.glintC,
      glintO: palette.glintO,
      glintX: palette.glintX,
      cloudTop: atmosphere(palette.cloudTop),
      cloudBottom: atmosphere(palette.cloudBottom),
      overlayColour: palette.overlayColour,
      overlayAlpha: palette.overlayAlpha,
      overlayCentreAlpha: palette.overlayCentreAlpha,
      overlayCentre: palette.overlayCentre,
      dayLife: palette.dayLife,
      fireflies: palette.fireflies,
      captionColour: palette.captionColour,
    );
  }
}

MeadowSeasonShift meadowLitShift(MeadowSeasonShift shift, MeadowTint tint) =>
    shift.then(
      MeadowSeasonShift(<double>[
        tint.keep, 0, 0, tint.red, //
        0, tint.keep, 0, tint.green, //
        0, 0, tint.keep, tint.blue, //
      ]),
    );
