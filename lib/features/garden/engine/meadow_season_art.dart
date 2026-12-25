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

const double _lumaRed = 0.299;
const double _lumaGreen = 0.587;
const double _lumaBlue = 0.114;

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

  static MeadowSeasonShift goldFromGreen(double amount) =>
      MeadowSeasonShift(<double>[
        1, 0.85 * amount, -0.85 * amount, 0, //
        0, 1 - 0.16 * amount, 0, 0, //
        0, 0, 1 - 0.45 * amount, 0, //
      ]);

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
    this.bloomSnow = 0,
    this.ice = 0,
    this.fog = 1,
    this.nightLift = 0,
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
  final double bloomSnow;
  final double ice;
  final double fog;
  final double nightLift;
}

const Color meadowSnowLight = Color.fromRGBO(244, 247, 252, 1);
const Color meadowSnowShade = Color.fromRGBO(196, 208, 226, 1);
const Color meadowIce = Color.fromRGBO(158, 196, 210, 1);
const Color meadowIceCrack = Color.fromRGBO(118, 150, 168, 1);
const double meadowGroundCell = 22;
const double meadowRockCell = 34;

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
  ground: MeadowSeasonShift.toward(const Color.fromRGBO(200, 158, 82, 1), 0.7),
  grass: MeadowSeasonShift.toward(const Color.fromRGBO(210, 182, 112, 1), 0.8),
  foliage: MeadowSeasonShift.goldFromGreen(1),
  rock: MeadowSeasonShift.toward(const Color.fromRGBO(170, 150, 130, 1), 0.12),
  lake: MeadowSeasonShift.toward(
    const Color.fromRGBO(118, 136, 150, 1),
    0.5,
  ).then(MeadowSeasonShift.saturation(0.75)),
  sky: MeadowSeasonShift.toward(const Color.fromRGBO(238, 206, 160, 1), 0.18),
  falls: MeadowSeasonShift.saturation(0.85),
  fog: 1.45,
);

final MeadowSeasonLook _winter = MeadowSeasonLook(
  ground: MeadowSeasonShift.saturation(
    0.45,
  ).then(MeadowSeasonShift.toward(const Color.fromRGBO(150, 140, 122, 1), 0.3)),
  grass: MeadowSeasonShift.toward(
    const Color.fromRGBO(186, 172, 136, 1),
    0.7,
  ).then(MeadowSeasonShift.saturation(0.55)),
  foliage: MeadowSeasonShift.saturation(0.55)
      .then(MeadowSeasonShift.channels(0.82, 0.9, 1.04))
      .then(MeadowSeasonShift.gain(0.86)),
  rock: MeadowSeasonShift.saturation(0.6),
  lake: MeadowSeasonShift.saturation(0.5),
  sky: MeadowSeasonShift.saturation(
    0.45,
  ).then(MeadowSeasonShift.toward(const Color.fromRGBO(178, 192, 208, 1), 0.3)),
  falls: MeadowSeasonShift.toward(const Color.fromRGBO(214, 232, 244, 1), 0.55),
  grassOpacity: 0.4,
  groundSnow: 1,
  rockSnow: 1,
  rockSnowLine: 1,
  bloomSnow: 1,
  ice: 1,
  fog: 1.1,
  nightLift: 0.4,
);

MeadowSeasonLook meadowSeasonLook(Season season) => switch (season) {
  Season.spring => _spring,
  Season.summer => _summer,
  Season.autumn => _autumn,
  Season.winter => _winter,
};

bool meadowSeasonIsPlain(SeasonMoment moment) =>
    moment.isSettled && moment.season == Season.summer;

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

  double bloomSnowAt(double order) => _between(
    from.bloomSnow,
    to.bloomSnow,
    progress(order, SeasonChannel.snow),
  );

  MeadowPalette palette(MeadowPalette palette) {
    if (isPlain) {
      return palette;
    }
    final double t = air;
    final MeadowSeasonShift sky = from.sky.lerp(to.sky, t);
    final MeadowSeasonShift falls = from.falls.lerp(to.falls, t);
    final double fog = _between(from.fog, to.fog, t);
    final double lift = 1 - _between(from.nightLift, to.nightLift, t);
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
      overlayAlpha: palette.overlayAlpha * lift,
      overlayCentreAlpha: palette.overlayCentreAlpha * lift,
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
