import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/scene/meadow_mountains.dart';
import 'package:field_notes/features/garden/scene/meadow_water.dart';

const int _firstFallSalt = 0x5BD1E995;
const int _secondFallSalt = 0x165667B1;
const int _secondStreamSalt = 0x27D4EB2F;
const double _secondFallScale = 0.62;
const double meadowRingPeriod = 3.4;
const double meadowRingStagger = 1.7;
const double _wetMoisture = 0.55;
const double _overLake = 400;
const double _plainLipT = 0.42;
const double _lipSlideStep = 0.01;
const double _footReach = 14;
const double _cleftAboveForest = 5;
const double _forestAboveBase = 4;
const double _dropAboveCleft = 8;
const double _alcoveBelowForest = 4;
const double _mistLift = 34;
const double _mistHalfWidth = 60;
const double _mistHeight = 46;

const int _shortSort = 7;

int _countRun<T>(List<T> work, double Function(T a, T b) order) {
  int run = 2;
  final bool descending = order(work[1], work[0]) < 0;
  T previous = work[1];
  for (int i = 2; i < work.length; i++) {
    final double o = order(work[i], previous);
    if (descending ? o >= 0 : o < 0) {
      break;
    }
    previous = work[i];
    run++;
  }
  if (descending) {
    for (int lo = 0, hi = run - 1; lo < hi; lo++, hi--) {
      final T swap = work[lo];
      work[lo] = work[hi];
      work[hi] = swap;
    }
  }
  return run;
}

List<T> meadowEngineSort<T>(List<T> input, double Function(T a, T b) compare) {
  final List<T> work = List<T>.of(input);
  final int n = work.length;
  if (n < 2) {
    return work;
  }
  double order(T a, T b) {
    final double v = compare(a, b);
    return v.isNaN ? 0 : v;
  }

  final int run = n <= _shortSort ? 1 : _countRun(work, order);
  for (int start = run; start < n; start++) {
    int left = 0;
    int right = start;
    final T pivot = work[start];
    while (left < right) {
      final int mid = left + ((right - left) >> 1);
      if (order(pivot, work[mid]) < 0) {
        right = mid;
      } else {
        left = mid + 1;
      }
    }
    for (int p = start; p > left; p--) {
      work[p] = work[p - 1];
    }
    work[left] = pivot;
  }
  return work;
}

class MeadowDroplet {
  const MeadowDroplet({
    this.x = 0,
    this.y = 0,
    this.radius = 0.75,
    required this.rise,
    required this.dx,
    required this.duration,
    required this.delay,
  });

  final double x;
  final double y;
  final double radius;
  final double rise;
  final double dx;
  final double duration;
  final double delay;
}

class MeadowPuff {
  const MeadowPuff({
    this.x = 0,
    this.rx = 1,
    required this.rise,
    required this.duration,
    required this.delay,
  });

  final double x;
  final double rx;
  final double rise;
  final double duration;
  final double delay;
}

class MeadowFallRing {
  const MeadowFallRing({required this.delay, this.period = meadowRingPeriod});

  final double delay;
  final double period;
}

class MeadowStreak {
  const MeadowStreak({
    required this.shape,
    required this.line,
    required this.period,
    required this.phase,
    required this.travel,
  });

  final MeadowShape shape;
  final List<Offset> line;
  final double period;
  final double phase;
  final double travel;

  double get delay => phase * period;
}

class MeadowFall {
  const MeadowFall({
    required this.lipX,
    required this.footX,
    required this.top,
    required this.base,
    required this.volume,
    required this.source,
    required this.lip,
    required this.stream,
    required this.streamWidth,
    required this.streamShapes,
    required this.sheet,
    required this.gloss,
    required this.alcove,
    required this.gorge,
    required this.gorgeTop,
    required this.forestTop,
    required this.topWidth,
    required this.footWidth,
    required this.spray,
    required this.puffs,
    required this.rings,
    required this.streaks,
    required this.gapX,
    required this.gapHalf,
  });

  final double lipX;
  final double footX;
  final double top;
  final double base;
  final double volume;
  final Offset source;
  final Offset lip;
  final List<Offset> stream;
  final double streamWidth;
  final List<MeadowShape> streamShapes;
  final List<Offset> sheet;
  final List<Offset> gloss;
  final MeadowShape alcove;
  final List<MeadowShape> gorge;
  final double gorgeTop;
  final double forestTop;
  final double topWidth;
  final double footWidth;
  final List<MeadowDroplet> spray;
  final List<MeadowPuff> puffs;
  final List<MeadowFallRing> rings;
  final List<MeadowStreak> streaks;
  final double gapX;
  final double gapHalf;

  Rect get mist => Rect.fromLTWH(
    footX - _mistHalfWidth,
    base - _mistLift,
    _mistHalfWidth * 2,
    _mistHeight,
  );

  Rect get bounds {
    final List<Offset> points = <Offset>[...sheet, ...gloss];
    double left = points.first.dx;
    double right = left;
    double upper = points.first.dy;
    double lower = upper;
    for (final Offset p in points) {
      left = math.min(left, p.dx);
      right = math.max(right, p.dx);
      upper = math.min(upper, p.dy);
      lower = math.max(lower, p.dy);
    }
    return Rect.fromLTRB(left, upper, right, lower).inflate(2);
  }
}

class MeadowFallSetting {
  const MeadowFallSetting({
    required this.seed,
    required this.water,
    required this.skirt,
    required this.lakeTop,
    required this.lakeMid,
    required this.structure,
    required this.snow,
    required this.beds,
    required this.moisture,
  });

  final int seed;
  final MeadowWater water;
  final MeadowSampled skirt;
  final MeadowSampled lakeTop;
  final double lakeMid;
  final MeadowStructure structure;
  final MeadowSnow snow;
  final List<MeadowBed> beds;
  final double moisture;
}

class _Gully {
  const _Gully({
    required this.at,
    required this.dir,
    required this.mouth,
    required this.tongue,
    required this.face,
  });

  final Offset at;
  final Offset dir;
  final Offset mouth;
  final MeadowSnowTongue? tongue;
  final double face;
}

Offset? meadowGullyMouth(MeadowSaddle s, MeadowSampled skirt) {
  final Offset dir = meadowUnit(s.at, s.end);
  for (int d = 0; d < 420; d++) {
    final Offset p = Offset(s.at.dx + dir.dx * d, s.at.dy + dir.dy * d);
    if (p.dy >= skirt.at(p.dx)) {
      return p;
    }
  }
  return null;
}

List<MeadowFall> meadowFalls(MeadowFallSetting setting, MeadowRandom random) {
  final MeadowSampled skirt = setting.skirt;
  final MeadowSampled lakeTop = setting.lakeTop;
  final double lakeMid = setting.lakeMid;
  final List<_Gully> gullies = <_Gully>[
    for (int i = 0; i < setting.structure.saddles.length; i++)
      if (meadowGullyMouth(setting.structure.saddles[i], skirt)
          case final Offset mouth)
        _Gully(
          at: setting.structure.saddles[i].at,
          dir: meadowUnit(
            setting.structure.saddles[i].at,
            setting.structure.saddles[i].end,
          ),
          mouth: mouth,
          tongue: setting.snow.tongues
              .where((MeadowSnowTongue t) => t.saddle == i)
              .firstOrNull,
          face: mouth.dy - setting.structure.saddles[i].at.dy,
        ),
  ];
  double score(_Gully g) =>
      (g.tongue != null ? 2 : 0) +
      g.face / 80 -
      (g.mouth.dx - lakeMid).abs() / 700 +
      random.next() * 0.3;
  final List<_Gully> ranked = meadowEngineSort<_Gully>(
    gullies
        .where((_Gully q) => lakeTop.at(q.mouth.dx) < _overLake && q.face > 50)
        .toList(),
    (_Gully a, _Gully b) => score(b) - score(a),
  );
  final _Gully chosen = ranked.isNotEmpty
      ? ranked.first
      : _notch(setting, lakeMid);
  final MeadowFall first = _fallFrom(
    setting,
    chosen,
    random,
    scale: 1,
    salt: _firstFallSalt,
  );
  final List<_Gully> others = setting.moisture > _wetMoisture
      ? meadowEngineSort<_Gully>(
          gullies
              .where(
                (_Gully q) =>
                    !identical(q, chosen) &&
                    (q.mouth.dx - chosen.mouth.dx).abs() > 140 &&
                    lakeTop.at(q.mouth.dx) < _overLake &&
                    q.face > 48,
              )
              .toList(),
          (_Gully p, _Gully q) => q.face - p.face,
        )
      : const <_Gully>[];
  final MeadowFall? extra = others.isEmpty
      ? null
      : _fallFrom(
          setting,
          others.first,
          MeadowRandom((setting.seed ^ _secondStreamSalt) & 0xFFFFFFFF),
          scale: _secondFallScale,
          salt: _secondFallSalt,
        );
  return List<MeadowFall>.unmodifiable(<MeadowFall>[
    first,
    if (extra != null && (extra.footX - first.footX).abs() > 130) extra,
  ]);
}

_Gully _notch(MeadowFallSetting setting, double lakeMid) {
  final MeadowSampled skirt = setting.skirt;
  final MeadowSampled lakeTop = setting.lakeTop;
  final MeadowSnow snow = setting.snow;
  final List<(double, double, double)> notches = <(double, double, double)>[];
  for (double x = 40; x <= 1360; x += 6) {
    final double y = snow.ridgeAt(x);
    final bool low = const <double>[
      -30,
      -18,
      -9,
      9,
      18,
      30,
    ].every((double dx) => snow.ridgeAt(x + dx) <= y + 0.2);
    if (low && lakeTop.at(x) < _overLake && skirt.at(x) - y > 45) {
      notches.add((x, y, skirt.at(x) - y));
    }
  }
  final List<(double, double, double)> ranked =
      meadowEngineSort<(double, double, double)>(
        notches,
        (a, b) =>
            b.$3 -
            a.$3 -
            (b.$1 - lakeMid).abs() / 400 +
            (a.$1 - lakeMid).abs() / 400,
      );
  double x0;
  double y0;
  if (ranked.isNotEmpty) {
    x0 = ranked.first.$1;
    y0 = ranked.first.$2;
  } else {
    x0 = lakeMid;
    double best = -1;
    for (double x = lakeMid - 260; x <= lakeMid + 260; x += 6) {
      final double gap = skirt.at(x) - snow.ridgeAt(x);
      if (lakeTop.at(x) < _overLake && gap > best) {
        best = gap;
        x0 = x;
      }
    }
    y0 = snow.ridgeAt(x0);
  }
  return _Gully(
    at: Offset(x0, y0),
    dir: const Offset(0, 1),
    mouth: Offset(x0, skirt.at(x0)),
    tongue: null,
    face: skirt.at(x0) - y0,
  );
}

class _Crossing {
  const _Crossing(this.t, this.p);

  final double t;
  final Offset p;
}

Offset _lipOverLake(
  MeadowWater water,
  Offset source,
  Offset mouth,
  _Crossing edge,
) {
  bool overLake(double x) => water.lakeTopAt(x) < _overLake;
  if (overLake(edge.p.dx - _footReach) && overLake(edge.p.dx + _footReach)) {
    return edge.p;
  }
  final double lakeCentre = (water.lakeLeftX + water.lakeRightX) / 2;
  final double left = math.min(water.lakeLeftX + _footReach, lakeCentre);
  final double right = math.max(water.lakeRightX - _footReach, lakeCentre);
  for (int step = 0; ; step++) {
    final double t = edge.t + step * _lipSlideStep;
    if (t > 1) {
      return Offset(meadowClamp(mouth.dx, left, right), mouth.dy);
    }
    final Offset p = meadowAlong(source, mouth, t);
    if (p.dx >= left && p.dx <= right) {
      return p;
    }
  }
}

double _forestTopAt(MeadowFallSetting setting, double x) => math.min(
  setting.skirt.at(x),
  setting.water.lakeTopAt(x) + 1 - _forestAboveBase,
);

Offset _lipAboveCleft(MeadowFallSetting setting, Offset source, Offset lip) {
  final double cleftTop = _forestTopAt(setting, lip.dx) - _cleftAboveForest;
  final double lifted = cleftTop - _dropAboveCleft;
  final bool streamStillFalls = lifted > source.dy + _dropAboveCleft;
  return lip.dy < cleftTop || !streamStillFalls ? lip : Offset(lip.dx, lifted);
}

MeadowFall _fallFrom(
  MeadowFallSetting setting,
  _Gully g,
  MeadowRandom rr, {
  required double scale,
  required int salt,
}) {
  final double moisture = setting.moisture;
  final Offset source = g.tongue?.tip ?? Offset(g.at.dx, g.at.dy + 1);
  final Offset mouth = g.mouth;
  final List<_Crossing> crossings = <_Crossing>[];
  for (final MeadowBed b in setting.beds) {
    for (double t = 0.16; t <= 0.94; t += 0.01) {
      final Offset p = meadowAlong(source, mouth, t);
      if ((b.at(p.dx) - p.dy).abs() < 1.2) {
        crossings.add(_Crossing(t, p));
        break;
      }
    }
  }
  final List<_Crossing> sorted = meadowEngineSort<_Crossing>(
    crossings,
    (_Crossing a, _Crossing b) => a.t - b.t,
  );
  final Offset lip = _lipAboveCleft(
    setting,
    source,
    _lipOverLake(
      setting.water,
      source,
      mouth,
      sorted.where((_Crossing c) => c.t <= 0.6).firstOrNull ??
          _Crossing(_plainLipT, meadowAlong(source, mouth, _plainLipT)),
    ),
  );
  final double volume =
      meadowLerp(2.6, 5.6, moisture) * (g.tongue != null ? 1.12 : 0.92) * scale;
  final double streamW = volume * 0.55;
  final double wig = rr.next() * 6.28;
  final Offset normal = Offset(-g.dir.dy, g.dir.dx);
  final List<(Offset, double)> streamPts = <(Offset, double)>[];
  for (int i = 0; i <= 40; i++) {
    final double t = i / 40;
    final Offset c = meadowAlong(source, lip, t);
    final double sway =
        (math.sin(t * 4.2 + wig) * 1.8 + math.sin(t * 11 + wig * 2) * 0.5) *
        math.sin(math.pi * t);
    streamPts.add((
      Offset(c.dx + normal.dx * sway, c.dy + normal.dy * sway),
      t,
    ));
  }
  rr.next();
  if (rr.next() < 0.6) {
    rr.next();
  }
  final List<Offset> ribbonLeft = <Offset>[];
  final List<Offset> ribbonRight = <Offset>[];
  for (int i = 0; i < streamPts.length; i++) {
    final Offset a = streamPts[math.max(0, i - 1)].$1;
    final Offset b = streamPts[math.min(streamPts.length - 1, i + 1)].$1;
    final Offset tn = meadowUnit(a, b);
    final double nx = -tn.dy;
    final double ny = tn.dx;
    final double hw = meadowLerp(
      0.45,
      streamW / 2,
      math.pow(streamPts[i].$2, 1.6).toDouble(),
    );
    final Offset p = streamPts[i].$1;
    ribbonLeft.add(Offset(p.dx - nx * hw, p.dy - ny * hw));
    ribbonRight.add(Offset(p.dx + nx * hw, p.dy + ny * hw));
  }

  final MeadowRandom rf = MeadowRandom((setting.seed ^ salt) & 0xFFFFFFFF);
  final double wTop = volume * 0.8;
  final double wBot = wTop * meadowLerp(1.3, 1.55, rr.next());
  final double x0 = lip.dx;
  final double ya = lip.dy;
  final double base = setting.water.lakeTopAt(x0) + 1;
  final double forestTop = _forestTopAt(setting, x0);
  final double len = base - ya;
  final double lean = meadowLerp(-3, 3, rf.next());
  final double footLean = lean + meadowLerp(-2.5, 2.5, rf.next());
  final Offset inflow = meadowUnit(
    streamPts[math.max(0, streamPts.length - 4)].$1,
    lip,
  );
  final double carry = meadowClamp(
    6 * inflow.dx / math.max(0.35, inflow.dy),
    -8,
    8,
  );
  double cx(double t) =>
      x0 +
      carry * (1 - math.exp(-len * t / 6)) +
      lean * meadowSmoothstep(0, 0.6, t) +
      (footLean - lean) * meadowSmoothstep(0.6, 1, t);
  double hwAt(double t) {
    final double hw =
        meadowLerp(wTop / 2, wBot / 2, math.pow(t, 0.8).toDouble()) *
        (1 + 0.5 * meadowSmoothstep(0.82, 1, t));
    return meadowLerp(streamW / 2, hw, meadowSmoothstep(0, 8, len * t));
  }

  const int sheetSteps = 36;
  final List<Offset> sheetLeft = <Offset>[];
  final List<Offset> sheetRight = <Offset>[];
  final List<Offset> glossLeft = <Offset>[];
  final List<Offset> glossRight = <Offset>[];
  for (int k = 0; k <= sheetSteps; k++) {
    final double t = k / sheetSteps;
    final double y = ya + len * t;
    final double c = cx(t);
    final double hw = hwAt(t);
    final double rag = t > 0.78
        ? math.sin(k * 2.7) * 0.55 * meadowSmoothstep(0.78, 1, t)
        : 0;
    sheetLeft.add(Offset(c - hw - rag, y));
    sheetRight.add(Offset(c + hw + rag * 0.6, y));
    glossLeft.add(Offset(c - hw * 0.62, y));
    glossRight.add(Offset(c - hw * 0.08, y));
  }
  final int count = meadowRoundHalfUp(meadowLerp(3, 6, moisture)).toInt();
  final List<MeadowStreak> streaks = <MeadowStreak>[];
  for (int k = 0; k < count; k++) {
    final double fx = meadowLerp(-0.34, 0.34, (k + rr.next() * 0.6) / count);
    final double phase = rr.next();
    final List<Offset> line = List<Offset>.unmodifiable(<Offset>[
      for (int q = 0; q <= 14; q++)
        () {
          final double t = meadowLerp(0.02, 0.96, q / 14);
          return Offset(cx(t) + fx * hwAt(t) * 2, ya + len * t);
        }(),
    ]);
    final bool fine = k.isOdd;
    final double width = meadowLerp(0.5, 0.95, rr.next());
    final double opacity = meadowLerp(0.4, 0.75, rr.next());
    streaks.add(
      MeadowStreak(
        shape: MeadowShape.stroke(
          MeadowOutline.polyline(line),
          role: MeadowRole.wfHi,
          width: width,
          opacity: opacity,
          dash: fine ? const <double>[3, 13] : const <double>[5, 9],
          rounded: true,
        ),
        line: line,
        period: fine ? 0.91 : 1.1,
        phase: phase,
        travel: fine ? 32 : 28,
      ),
    );
  }
  final List<Offset> wet = <Offset>[];
  final double wetEnd = math.max(forestTop + _alcoveBelowForest, ya);
  for (int k = 0; k <= 12; k++) {
    final double t = k / 12;
    final double y = meadowLerp(ya, wetEnd, t);
    final double tt = (y - ya) / len;
    wet.add(
      Offset(
        cx(tt) -
            hwAt(tt) -
            meadowLerp(wTop * 0.5, wBot * 0.75, t) -
            math.sin(t * 9) * 0.8,
        y,
      ),
    );
  }
  for (int k = 12; k >= 0; k--) {
    final double t = k / 12;
    final double y = meadowLerp(ya, wetEnd, t);
    final double tt = (y - ya) / len;
    wet.add(
      Offset(
        cx(tt) +
            hwAt(tt) +
            meadowLerp(wTop * 0.5, wBot * 0.75, t) +
            math.sin(t * 7) * 0.8,
        y,
      ),
    );
  }
  final double gorgeTop = math.max(forestTop - _cleftAboveForest, ya);
  final double gorgeSpread = meadowLerp(1.6, 3, rf.next());
  double gorgeHalf(double y) {
    final double t = (y - ya) / len;
    return hwAt(t) +
        meadowLerp(
          gorgeSpread * 0.7,
          gorgeSpread * 1.6,
          meadowSmoothstep(gorgeTop, base, y),
        );
  }

  final List<Offset> gorgeLeft = <Offset>[];
  final List<Offset> gorgeRight = <Offset>[];
  for (int k = 0; k <= 10; k++) {
    final double y = meadowLerp(gorgeTop, base - 0.5, k / 10);
    final double t = (y - ya) / len;
    final double jitter = math.sin(k * 2.1 + lean) * 0.7;
    gorgeLeft.add(Offset(cx(t) - gorgeHalf(y) - jitter, y));
    gorgeRight.add(Offset(cx(t) + gorgeHalf(y) + jitter * 0.6, y));
  }
  final double footX = cx(1);
  final double footHalf = gorgeHalf(base);
  rf
    ..next()
    ..next();
  final List<MeadowDroplet> spray = <MeadowDroplet>[
    for (int k = 0; k < 8; k++)
      () {
        final double x =
            footX + meadowLerp(-1.6, 1.6, (k + rf.next()) / 8) * wBot;
        final double y = base - meadowLerp(0.5, 3, rf.next());
        final double radius = meadowLerp(0.45, 1.05, rf.next());
        final double rise = meadowLerp(10, 26, rf.next());
        final double dx = meadowLerp(-5, 5, rf.next());
        final double duration = meadowLerp(1.9, 3.3, rf.next());
        final double delay = -rf.next() * 3.3;
        return MeadowDroplet(
          x: x,
          y: y,
          radius: radius,
          rise: rise,
          dx: dx,
          duration: duration,
          delay: delay,
        );
      }(),
  ];
  final List<MeadowPuff> puffs = <MeadowPuff>[
    for (int k = 0; k < 3; k++)
      () {
        final double x = footX + meadowLerp(-0.8, 0.8, rf.next()) * wBot;
        final double rx = wBot * meadowLerp(1.7, 2.6, rf.next());
        final double rise = meadowLerp(14, 24, rf.next());
        final double duration = meadowLerp(5, 6.8, rf.next());
        final double delay = -k * 2.1 - rf.next();
        return MeadowPuff(
          x: x,
          rx: rx,
          rise: rise,
          duration: duration,
          delay: delay,
        );
      }(),
  ];
  final List<Offset> stream = List<Offset>.unmodifiable(<Offset>[
    for (final (Offset, double) p in streamPts) p.$1,
  ]);
  return MeadowFall(
    lipX: x0,
    footX: footX,
    top: ya,
    base: base,
    volume: volume,
    source: source,
    lip: lip,
    stream: stream,
    streamWidth: streamW,
    streamShapes: List<MeadowShape>.unmodifiable(<MeadowShape>[
      MeadowShape.stroke(
        MeadowOutline.polyline(<Offset>[
          for (final Offset p in stream) p + const Offset(1.1, 0.5),
        ]),
        role: MeadowRole.rS,
        width: meadowLerp(1, streamW, streamPts.last.$2) + 1.4,
        opacity: 0.3,
        rounded: true,
      ),
      MeadowShape.fill(
        MeadowOutline.polygon(<Offset>[...ribbonLeft, ...ribbonRight.reversed]),
        role: MeadowRole.wf,
        opacity: 0.96,
      ),
      MeadowShape.stroke(
        MeadowOutline.polyline(stream),
        role: MeadowRole.wfHi,
        width: 0.6,
        opacity: 0.6,
        dash: const <double>[2, 7],
        rounded: true,
      ),
    ]),
    sheet: List<Offset>.unmodifiable(<Offset>[
      ...sheetLeft,
      ...sheetRight.reversed,
    ]),
    gloss: List<Offset>.unmodifiable(<Offset>[
      ...glossLeft,
      ...glossRight.reversed,
    ]),
    alcove: MeadowShape.shaded(
      MeadowOutline.polygon(wet),
      MeadowShade.vertical(
        from: ya,
        to: base,
        stops: const <MeadowShadeStop>[
          MeadowShadeStop(0, 0.34, role: MeadowRole.rS),
          MeadowShadeStop(1, 0.12, role: MeadowRole.rS),
        ],
      ),
    ),
    gorge: List<MeadowShape>.unmodifiable(<MeadowShape>[
      if (gorgeTop < base - 3)
        MeadowShape.shaded(
          MeadowOutline.polygon(<Offset>[...gorgeLeft, ...gorgeRight.reversed]),
          MeadowShade.vertical(
            from: gorgeTop,
            to: base,
            stops: const <MeadowShadeStop>[
              MeadowShadeStop(0, 0, role: MeadowRole.wetRock),
              MeadowShadeStop(0.3, 0.85, role: MeadowRole.wetRock),
              MeadowShadeStop(1, 0.78, role: MeadowRole.wetRock),
            ],
          ),
        ),
    ]),
    gorgeTop: gorgeTop,
    forestTop: forestTop,
    topWidth: wTop,
    footWidth: wBot,
    spray: List<MeadowDroplet>.unmodifiable(spray),
    puffs: List<MeadowPuff>.unmodifiable(puffs),
    rings: const <MeadowFallRing>[
      MeadowFallRing(delay: 0),
      MeadowFallRing(delay: -meadowRingStagger),
    ],
    streaks: List<MeadowStreak>.unmodifiable(streaks),
    gapX: footX,
    gapHalf: footHalf + 2.5,
  );
}
