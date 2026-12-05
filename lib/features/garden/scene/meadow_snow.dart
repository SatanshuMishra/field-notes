import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/scene/meadow_climate.dart';

const double _ridgeLeft = -20;
const double _ridgeStep = 1440 / 128;
const double _noiseSpan = 1700;
const double _noiseShift = 120;
const double _scanLeft = -20;
const double _scanRight = 1420;
const double _scanStep = 3;

double meadowHypot(double dx, double dy) {
  final double ax = dx.abs();
  final double ay = dy.abs();
  final double largest = math.max(ax, ay);
  if (largest == 0) {
    return 0;
  }
  double sum = 0;
  double compensation = 0;
  for (final double value in <double>[ax, ay]) {
    final double n = value / largest;
    final double summand = n * n - compensation;
    final double preliminary = sum + summand;
    compensation = (preliminary - sum) - summand;
    sum = preliminary;
  }
  return math.sqrt(sum) * largest;
}

Offset meadowUnit(Offset from, Offset to) {
  final double dx = to.dx - from.dx;
  final double dy = to.dy - from.dy;
  final double hypot = meadowHypot(dx, dy);
  final double length = hypot == 0 ? 1 : hypot;
  return Offset(dx / length, dy / length);
}

Offset meadowAlong(Offset from, Offset to, double t) =>
    Offset(meadowLerp(from.dx, to.dx, t), meadowLerp(from.dy, to.dy, t));

class MeadowSampled {
  const MeadowSampled(this.values, {required this.left, required this.step});

  factory MeadowSampled.ridge(List<Offset> ridge) => MeadowSampled(
    List<double>.unmodifiable(ridge.map((Offset p) => p.dy)),
    left: _ridgeLeft,
    step: _ridgeStep,
  );

  final List<double> values;
  final double left;
  final double step;

  double at(double x) {
    final double t = (x - left) / step;
    final int i = meadowClamp(
      t.floorToDouble(),
      0,
      (values.length - 2).toDouble(),
    ).toInt();
    return meadowLerp(values[i], values[i + 1], t - i);
  }
}

class MeadowValueNoise {
  const MeadowValueNoise(this.values, this.step);

  factory MeadowValueNoise.draw(MeadowRandom random, double step) =>
      MeadowValueNoise(
        List<double>.unmodifiable(<double>[
          for (int i = 0; i < (_noiseSpan / step).ceil() + 4; i++)
            random.next() * 2 - 1,
        ]),
        step,
      );

  final List<double> values;
  final double step;

  double at(double x) {
    final double t = (x + _noiseShift) / step;
    final int i = meadowClamp(
      t.floorToDouble(),
      0,
      (values.length - 2).toDouble(),
    ).toInt();
    return meadowLerp(values[i], values[i + 1], meadowSmoothstep(0, 1, t - i));
  }
}

class MeadowFbm {
  const MeadowFbm(this.octaves, this.amplitude);

  factory MeadowFbm.draw(
    MeadowRandom random,
    double amplitude,
    List<double> steps,
  ) => MeadowFbm(
    List<MeadowValueNoise>.unmodifiable(<MeadowValueNoise>[
      for (final double step in steps) MeadowValueNoise.draw(random, step),
    ]),
    amplitude,
  );

  final List<MeadowValueNoise> octaves;
  final double amplitude;

  double at(double x) {
    double sum = 0;
    for (int i = 0; i < octaves.length; i++) {
      sum = sum + octaves[i].at(x) * amplitude / (1 << i);
    }
    return sum;
  }
}

class MeadowBed {
  const MeadowBed.traced(List<Offset> this.points, {required this.width})
    : start = 0,
      dip = 0;

  const MeadowBed.straight({
    required this.start,
    required this.dip,
    required this.width,
  }) : points = null;

  factory MeadowBed.of(List<Offset> raw, {required double width}) {
    final List<Offset> kept = <Offset>[
      for (int i = 0; i < raw.length; i++)
        if (i == 0 || raw[i].dx > raw[i - 1].dx + 0.01) raw[i],
    ]..sort((Offset a, Offset b) => a.dx.compareTo(b.dx));
    return MeadowBed.traced(List<Offset>.unmodifiable(kept), width: width);
  }

  final List<Offset>? points;
  final double start;
  final double dip;
  final double width;

  double at(double x) {
    final List<Offset>? pts = points;
    if (pts == null) {
      return start + dip * x;
    }
    if (x <= pts.first.dx) {
      return pts.first.dy;
    }
    int lo = 0;
    int hi = pts.length - 1;
    while (hi - lo > 1) {
      final int mid = (lo + hi) >> 1;
      if (pts[mid].dx <= x) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final Offset a = pts[lo];
    final Offset b = pts[hi];
    return b.dx == a.dx
        ? a.dy
        : meadowLerp(a.dy, b.dy, (x - a.dx) / (b.dx - a.dx));
  }
}

List<MeadowBed> meadowPseudoBeds(
  MeadowRandom random,
  List<MeadowBed> beds, {
  required double top,
  required double bottom,
}) {
  final double dip = beds.isNotEmpty
      ? (beds.first.at(1400) - beds.first.at(0)) / 1400
      : 0.2;
  final List<MeadowBed> out = <MeadowBed>[];
  for (
    double y = top - dip * 700 - 60;
    y < bottom + dip * 700;
    y += meadowLerp(8, 14, random.next())
  ) {
    out.add(
      MeadowBed.straight(
        start: y,
        dip: dip,
        width: meadowLerp(1.6, 2.8, random.next()),
      ),
    );
  }
  return List<MeadowBed>.unmodifiable(out);
}

class MeadowPeak {
  const MeadowPeak({required this.index, required this.at, required this.foot});

  final int index;
  final Offset at;
  final Offset foot;
}

class MeadowSaddle {
  const MeadowSaddle({
    required this.index,
    required this.at,
    required this.end,
  });

  final int index;
  final Offset at;
  final Offset end;
}

class MeadowStructure {
  const MeadowStructure({required this.peaks, required this.saddles});

  factory MeadowStructure.of({
    required List<Offset> ridge,
    required List<int> peaks,
    required List<Offset?> feet,
    required double bottom,
  }) {
    final List<MeadowPeak> tops = <MeadowPeak>[
      for (int k = 0; k < peaks.length; k++)
        MeadowPeak(
          index: peaks[k],
          at: ridge[peaks[k]],
          foot:
              (k < feet.length ? feet[k] : null) ??
              Offset(ridge[peaks[k]].dx, bottom + 40),
        ),
    ];
    final List<MeadowSaddle> saddles = <MeadowSaddle>[];
    for (int k = 0; k < tops.length - 1; k++) {
      int j = tops[k].index;
      for (int q = tops[k].index; q <= tops[k + 1].index; q++) {
        if (ridge[q].dy > ridge[j].dy) {
          j = q;
        }
      }
      saddles.add(
        MeadowSaddle(
          index: j,
          at: ridge[j],
          end: Offset(
            (tops[k].foot.dx + tops[k + 1].foot.dx) / 2,
            (tops[k].foot.dy + tops[k + 1].foot.dy) / 2,
          ),
        ),
      );
    }
    return MeadowStructure(
      peaks: List<MeadowPeak>.unmodifiable(tops),
      saddles: List<MeadowSaddle>.unmodifiable(saddles),
    );
  }

  static const MeadowStructure none = MeadowStructure(
    peaks: <MeadowPeak>[],
    saddles: <MeadowSaddle>[],
  );

  final List<MeadowPeak> peaks;
  final List<MeadowSaddle> saddles;
}

class MeadowSnowStyle {
  const MeadowSnowStyle({
    required this.edge,
    required this.fringe,
    required this.dots,
    required this.snap,
    required this.slack,
    required this.dip,
    required this.dipWidth,
    required this.rib,
    required this.ribReach,
    required this.zone,
    required this.reach,
    required this.width,
    required this.ribWidth,
  });

  static const MeadowSnowStyle far = MeadowSnowStyle(
    edge: 9,
    fringe: 8,
    dots: 0,
    snap: 0,
    slack: 0,
    dip: 0,
    dipWidth: 1,
    rib: 0,
    ribReach: 1,
    zone: 0,
    reach: (0, 0),
    width: (0, 0),
    ribWidth: 0,
  );

  static const MeadowSnowStyle high = MeadowSnowStyle(
    edge: 17,
    slack: 12,
    dip: 10,
    dipWidth: 14,
    rib: 9,
    ribReach: 10,
    zone: 30,
    reach: (8, 20),
    width: (3, 5.5),
    ribWidth: 1.5,
    fringe: 0,
    dots: 24,
    snap: 0,
  );

  static const MeadowSnowStyle massif = MeadowSnowStyle(
    edge: 20,
    slack: 16,
    dip: 13,
    dipWidth: 16,
    rib: 13,
    ribReach: 12,
    zone: 46,
    reach: (14, 30),
    width: (5, 8.5),
    ribWidth: 2.1,
    fringe: 0,
    dots: 22,
    snap: 0.45,
  );

  final double edge;
  final double fringe;
  final int dots;
  final double snap;
  final double slack;
  final double dip;
  final double dipWidth;
  final double rib;
  final double ribReach;
  final double zone;
  final (double, double) reach;
  final (double, double) width;
  final double ribWidth;
}

class MeadowSnowTongue {
  const MeadowSnowTongue({
    required this.saddle,
    required this.tip,
    required this.outline,
  });

  final int saddle;
  final Offset tip;
  final List<Offset> outline;
}

class MeadowSnowDot {
  const MeadowSnowDot(this.from, this.to);

  final Offset from;
  final Offset to;
}

class _PeakShape {
  const _PeakShape(this.k, this.skew);

  final double k;
  final double skew;
}

class _SaddleShape {
  const _SaddleShape(this.k, this.w);

  final double k;
  final double w;
}

double _vee(double d, double w, double power) =>
    math.pow(math.max(0.0, 1 - d.abs() / w), power).toDouble();

double _tongue(double d, double w) => math
    .pow(math.max(0.0, 1 - math.pow(d.abs() / w, 1.4).toDouble()), 1.3)
    .toDouble();

class _SnowEdge {
  const _SnowEdge({
    required this.ridge,
    required this.line,
    required this.style,
    required this.structure,
    required this.noise,
    required this.jag,
    required this.peakShapes,
    required this.saddleShapes,
    required this.beds,
  });

  final MeadowSampled ridge;
  final double line;
  final MeadowSnowStyle style;
  final MeadowStructure structure;
  final MeadowFbm noise;
  final MeadowFbm jag;
  final List<_PeakShape> peakShapes;
  final List<_SaddleShape> saddleShapes;
  final List<MeadowBed> beds;

  double at(double x) {
    final double ys = line;
    final double top = ridge.at(x);
    final double depth0 = math.max(0.0, ys - top);
    double edge =
        ys +
        noise.at(x) * meadowClamp(depth0 / 45, 0.45, 1.5) +
        jag.at(x * 2.3) * 2.2;
    final List<MeadowSaddle> saddles = structure.saddles;
    for (int i = 0; i < saddles.length; i++) {
      final MeadowSaddle s = saddles[i];
      if (s.at.dy > ys + style.slack) {
        continue;
      }
      final double k = meadowClamp(
        (edge - s.at.dy) / math.max(1.0, s.end.dy - s.at.dy),
        0,
        1,
      );
      final double gx = meadowLerp(s.at.dx, s.end.dx, k);
      final double reach = math.max(0.0, ys - s.at.dy);
      final _SaddleShape sh = saddleShapes[i];
      final double tk = _tongue(x - gx, (style.dipWidth + 0.2 * reach) * sh.w);
      edge += ((style.dip + 0.3 * reach) * sh.k + jag.at(x * 1.7) * 4) * tk;
    }
    final List<MeadowPeak> peaks = structure.peaks;
    for (int i = 0; i < peaks.length; i++) {
      final MeadowPeak p = peaks[i];
      final _PeakShape sh = peakShapes[i];
      if (p.at.dy > ys - 4 || sh.k == 0) {
        continue;
      }
      final double height = ys - p.at.dy;
      final double k = meadowClamp(
        (edge - p.at.dy) / math.max(1.0, p.foot.dy - p.at.dy),
        0,
        1,
      );
      final double sx = meadowLerp(p.at.dx, p.foot.dx, k);
      final double d = x - sx;
      final double w = (style.ribReach + 0.3 * height) * (1 + sh.skew * d.sign);
      final double v = _vee(d, w, 1.15);
      edge -= math.min(
        0.55 * depth0,
        ((style.rib + 0.42 * height) * sh.k + jag.at(x) * 5) * v,
      );
    }
    if (beds.isNotEmpty && style.snap != 0) {
      double? best;
      for (final MeadowBed b in beds) {
        final double y = b.at(x);
        if (best == null || (y - edge).abs() < (best - edge).abs()) {
          best = y;
        }
      }
      if ((best! - edge).abs() < 4.5) {
        edge = meadowLerp(edge, best - 1, style.snap);
      }
    }
    if (depth0 > 10) {
      edge = math.max(edge, top + 0.2 * depth0);
    }
    return edge;
  }
}

class MeadowSnow {
  const MeadowSnow._(
    this._edge, {
    required this.snowline,
    required this.body,
    required this.ledges,
    required this.tongues,
    required this.ribs,
    required this.fringe,
    required this.dots,
  });

  factory MeadowSnow.build({
    required List<Offset> ridge,
    required MeadowStructure structure,
    required double snowline,
    required MeadowRandom random,
    required MeadowSnowStyle style,
    required List<MeadowBed>? beds,
  }) {
    final MeadowSampled ridgeAt = MeadowSampled.ridge(ridge);
    final MeadowFbm noise = MeadowFbm.draw(random, style.edge, const <double>[
      150,
      56,
      19,
      7,
    ]);
    final MeadowValueNoise patchNoise = MeadowValueNoise.draw(random, 26);
    final MeadowValueNoise ribNoise = MeadowValueNoise.draw(random, 3);
    final MeadowFbm jag = MeadowFbm.draw(random, 1, const <double>[23, 9]);
    final List<_PeakShape> peakShapes = <_PeakShape>[
      for (int i = 0; i < structure.peaks.length; i++) _peakShape(random),
    ];
    final List<_SaddleShape> saddleShapes = <_SaddleShape>[
      for (int i = 0; i < structure.saddles.length; i++)
        _SaddleShape(
          meadowLerp(0.55, 1.2, random.next()),
          meadowLerp(0.75, 1.25, random.next()),
        ),
    ];
    final _SnowEdge edge = _SnowEdge(
      ridge: ridgeAt,
      line: snowline,
      style: style,
      structure: structure,
      noise: noise,
      jag: jag,
      peakShapes: List<_PeakShape>.unmodifiable(peakShapes),
      saddleShapes: List<_SaddleShape>.unmodifiable(saddleShapes),
      beds: List<MeadowBed>.unmodifiable(beds ?? const <MeadowBed>[]),
    );
    final double ys = snowline;

    final List<List<(double, double, double)>> runs =
        <List<(double, double, double)>>[];
    List<(double, double, double)>? run;
    for (double x = _scanLeft; x <= _scanRight; x += _scanStep) {
      final double top = ridgeAt.at(x);
      final double y = edge.at(x);
      if (y - top > 1.2) {
        (run ??= <(double, double, double)>[]).add((x, top, y));
      } else if (run != null) {
        runs.add(run);
        run = null;
      }
    }
    if (run != null) {
      runs.add(run);
    }
    final List<List<Offset>> body = <List<Offset>>[
      for (final List<(double, double, double)> rn in runs)
        if (rn.length > 1)
          List<Offset>.unmodifiable(<Offset>[
            for (final (double, double, double) p in rn) Offset(p.$1, p.$2 - 3),
            for (final (double, double, double) p in rn.reversed)
              Offset(p.$1, p.$3),
          ]),
    ];

    final List<List<Offset>> ledges = <List<Offset>>[];
    for (final MeadowBed b in beds ?? const <MeadowBed>[]) {
      final List<(double, double, double)> seg = <(double, double, double)>[];
      void flush() {
        if (seg.length > 2) {
          final int n = seg.length - 1;
          ledges.add(
            List<Offset>.unmodifiable(<Offset>[
              for (int i = 0; i < seg.length; i++)
                Offset(
                  seg[i].$1,
                  seg[i].$2 - seg[i].$3 * math.sqrt(math.sin(math.pi * i / n)),
                ),
              for (final (double, double, double) p in seg.reversed)
                Offset(p.$1, p.$2 + 0.5),
            ]),
          );
        }
        seg.clear();
      }

      for (double x = _scanLeft; x <= _scanRight; x += _scanStep) {
        final double y = b.at(x);
        final double depth = y - edge.at(x);
        final bool inside = y > ridgeAt.at(x) + 2;
        final bool keep =
            inside &&
            depth > 0.5 &&
            depth < style.zone &&
            patchNoise.at(x * 1.9 + b.width * 97) >
                meadowLerp(-0.25, 0.65, depth / style.zone);
        if (keep) {
          seg.add((
            x,
            y,
            meadowLerp(3.4, 1.2, depth / style.zone) * (b.width / 2.4),
          ));
        } else {
          flush();
        }
      }
      flush();
    }

    final List<MeadowSnowTongue> tongues = <MeadowSnowTongue>[];
    for (int si = 0; si < structure.saddles.length; si++) {
      final MeadowSaddle s = structure.saddles[si];
      if (s.at.dy > ys + style.slack) {
        continue;
      }
      final Offset dir = meadowUnit(s.at, s.end);
      final double edgeHere = edge.at(s.at.dx + dir.dx * 10);
      final double length =
          math.max(0.0, edgeHere - s.at.dy) +
          meadowLerp(style.reach.$1, style.reach.$2, random.next());
      final Offset tip = Offset(
        s.at.dx + dir.dx * length,
        s.at.dy + dir.dy * length,
      );
      final Offset normal = Offset(-dir.dy, dir.dx);
      final double w0 = meadowLerp(
        style.width.$1,
        style.width.$2,
        random.next(),
      );
      final double wig = random.next() * 6.28;
      final List<Offset> left = <Offset>[];
      final List<Offset> right = <Offset>[];
      for (int i = 0; i <= 16; i++) {
        final double t = i / 16;
        final Offset c = meadowAlong(Offset(s.at.dx, s.at.dy - 4), tip, t);
        final double sway = math.sin(t * 4 + wig) * 2 * t;
        final double over = (t - 0.8) / 0.2;
        final double round = t > 0.8
            ? math.sqrt(math.max(0.0, 1 - over * over))
            : 1;
        final double hw =
            (w0 * (1 - 0.55 * t) + jag.at(c.dx * 3) * 0.8) * round + 0.3;
        left.add(
          Offset(
            c.dx + normal.dx * (sway - hw),
            c.dy + normal.dy * (sway - hw),
          ),
        );
        right.add(
          Offset(
            c.dx + normal.dx * (sway + hw),
            c.dy + normal.dy * (sway + hw),
          ),
        );
      }
      tongues.add(
        MeadowSnowTongue(
          saddle: si,
          tip: tip,
          outline: List<Offset>.unmodifiable(<Offset>[
            ...left,
            ...right.reversed,
          ]),
        ),
      );
    }

    final List<List<Offset>> ribs = <List<Offset>>[];
    void rib(Offset from, Offset to, double w0, double phase) {
      final List<(Offset, double)> pts = <(Offset, double)>[];
      for (int i = 0; i <= 20; i++) {
        final double t = i / 20;
        final Offset c = meadowAlong(from, to, t);
        if (c.dy > edge.at(c.dx) - 1.5) {
          break;
        }
        pts.add((c, t));
      }
      final List<(Offset, double)> piece = <(Offset, double)>[];
      void flushRib() {
        if (piece.length > 2) {
          ribs.add(
            List<Offset>.unmodifiable(<Offset>[
              for (final (Offset, double) p in piece)
                Offset(p.$1.dx + 1.1 - w0 * (1 - p.$2 * 0.7), p.$1.dy),
              for (final (Offset, double) p in piece.reversed)
                Offset(p.$1.dx + 1.1 + w0 * 0.55 * (1 - p.$2 * 0.7), p.$1.dy),
            ]),
          );
        }
        piece.clear();
      }

      for (final (Offset, double) p in pts) {
        if (p.$2 < 0.05 || ribNoise.at(p.$2 * 40 + phase) < -0.35) {
          flushRib();
        } else {
          piece.add(p);
        }
      }
      flushRib();
    }

    for (final MeadowPeak p in structure.peaks) {
      if (p.at.dy > ys - 6) {
        continue;
      }
      rib(p.at, p.foot, style.ribWidth, random.next() * 50);
      for (final double side in const <double>[-1, 1]) {
        if (random.next() < 0.45) {
          continue;
        }
        final double dx = side * meadowLerp(18, 46, random.next());
        final double sx = p.at.dx + dx;
        final double sy = ridgeAt.at(sx);
        if (sy > ys - 4) {
          continue;
        }
        final Offset end = Offset(p.foot.dx + dx * 1.3, p.foot.dy);
        rib(Offset(sx, sy + 1), end, style.ribWidth * 0.7, random.next() * 50);
      }
    }

    final List<List<Offset>> fringe = <List<Offset>>[];
    for (
      double x = -10 + random.next() * 20;
      x <= 1410;
      x += meadowLerp(26, 58, random.next())
    ) {
      final double top = ridgeAt.at(x);
      final double y = edge.at(x);
      if (y - top < 8 || style.fringe == 0) {
        continue;
      }
      final double slope = (ridgeAt.at(x + 10) - ridgeAt.at(x - 10)) / 20;
      final double lean =
          meadowClamp(slope * 0.9, -0.7, 0.7) +
          meadowLerp(-0.08, 0.08, random.next());
      final double len =
          meadowLerp(0.35, 1, random.next()) *
          style.fringe *
          meadowClamp((y - top) / 45, 0.4, 1.2);
      final double w0 = meadowLerp(2.2, 4.4, random.next());
      final List<Offset> left = <Offset>[];
      final List<Offset> right = <Offset>[];
      for (int i = 0; i <= 10; i++) {
        final double t = i / 10;
        final double cx = x + lean * len * t;
        final double cy = y - 3 + len * t;
        final double hw = w0 * math.pow(1 - t, 1.3) + 0.2;
        left.add(Offset(cx - hw, cy));
        right.add(Offset(cx + hw, cy));
      }
      fringe.add(
        List<Offset>.unmodifiable(<Offset>[...left, ...right.reversed]),
      );
    }

    final List<MeadowSnowDot> dots = <MeadowSnowDot>[];
    for (int k = 0; k < style.dots; k++) {
      final double x = meadowLerp(-20, 1420, random.next());
      final double top = ridgeAt.at(x);
      final double y0 = edge.at(x);
      if (y0 - top < 14) {
        continue;
      }
      final double y = meadowLerp(top + 6, y0 - 4, random.next());
      final double len = meadowLerp(2.5, 6, random.next());
      final double slope = (ridgeAt.at(x + 10) - ridgeAt.at(x - 10)) / 20;
      final Offset from = Offset(meadowTenth(x), meadowTenth(y));
      dots.add(
        MeadowSnowDot(
          from,
          from +
              Offset(
                meadowTenth(meadowClamp(slope, -0.7, 0.7) * len),
                meadowTenth(len),
              ),
        ),
      );
    }

    return MeadowSnow._(
      edge,
      snowline: snowline,
      body: List<List<Offset>>.unmodifiable(body),
      ledges: List<List<Offset>>.unmodifiable(ledges),
      tongues: List<MeadowSnowTongue>.unmodifiable(tongues),
      ribs: List<List<Offset>>.unmodifiable(ribs),
      fringe: List<List<Offset>>.unmodifiable(fringe),
      dots: List<MeadowSnowDot>.unmodifiable(dots),
    );
  }

  static _PeakShape _peakShape(MeadowRandom random) {
    final double k = random.next() < 0.18
        ? 0
        : meadowLerp(0.3, 1.05, random.next());
    return _PeakShape(k, meadowLerp(-0.55, 0.55, random.next()));
  }

  final _SnowEdge _edge;
  final double snowline;
  final List<List<Offset>> body;
  final List<List<Offset>> ledges;
  final List<MeadowSnowTongue> tongues;
  final List<List<Offset>> ribs;
  final List<List<Offset>> fringe;
  final List<MeadowSnowDot> dots;

  double edgeAt(double x) => _edge.at(x);

  double ridgeAt(double x) => _edge.ridge.at(x);
}

class MeadowMountainSnow {
  const MeadowMountainSnow({
    required this.far,
    required this.high,
    required this.massif,
  });

  final MeadowSnow far;
  final MeadowSnow high;
  final MeadowSnow massif;
}
