import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/render/meadow_motion.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';

const Offset meadowLightVignetteCentre = Offset(700, 268.8);
const Size meadowLightVignetteRadii = Size(1120, 576);
const double meadowLightVignetteClearStop = 0.62;
const Color meadowLightVignetteShade = Color.fromRGBO(40, 30, 20, 0.2);
const double meadowLightFaint = 0.004;
const double meadowRaysReach = 547.2;
const double _vignetteGapStop = 0.58;
const double _tintTolerance = 1 / 1024;

Rect meadowLightVignetteGap(Rect visible) {
  final double a = _vignetteGapStop * meadowLightVignetteRadii.width;
  final double b = _vignetteGapStop * meadowLightVignetteRadii.height;
  final double dx = math.max(
    (visible.left - meadowLightVignetteCentre.dx).abs(),
    (visible.right - meadowLightVignetteCentre.dx).abs(),
  );
  if (visible.isEmpty || dx >= a) {
    return Rect.zero;
  }
  final double h = b * math.sqrt(1 - (dx / a) * (dx / a));
  return Rect.fromLTRB(
    visible.left,
    meadowLightVignetteCentre.dy - h,
    visible.right,
    meadowLightVignetteCentre.dy + h,
  );
}

const double _raysInner = 120;
const double _raysGlow = 294;
const List<(double, double)> _beamStops = <(double, double)>[
  (0, 0),
  (3, 0.16),
  (6.5, 0),
  (17, 0),
];
const double _beamFrom = 3;
const List<(double, double)> _fineBeamStops = <(double, double)>[
  (0, 0),
  (4, 0.12),
  (9, 0),
  (23, 0),
];

typedef MeadowLand = double Function(Offset point);

class MeadowTint {
  const MeadowTint(this.keep, this.red, this.green, this.blue);

  static const MeadowTint none = MeadowTint(1, 0, 0, 0);

  final double keep;
  final double red;
  final double green;
  final double blue;

  MeadowTint then(Color colour, double alpha) => MeadowTint(
    keep * (1 - alpha),
    red * (1 - alpha) + colour.r * alpha,
    green * (1 - alpha) + colour.g * alpha,
    blue * (1 - alpha) + colour.b * alpha,
  );

  bool get isClear => keep >= 1 - 1e-9;

  bool sameAs(MeadowTint other) =>
      (keep - other.keep).abs() < _tintTolerance &&
      (red - other.red).abs() < _tintTolerance &&
      (green - other.green).abs() < _tintTolerance &&
      (blue - other.blue).abs() < _tintTolerance;

  Color onColour(Color colour) => Color.from(
    alpha: colour.a,
    red: (colour.r * keep + red).clamp(0.0, 1.0),
    green: (colour.g * keep + green).clamp(0.0, 1.0),
    blue: (colour.b * keep + blue).clamp(0.0, 1.0),
  );

  Color get atop {
    final double alpha = 1 - keep;
    if (alpha <= 0) {
      return const Color(0x00000000);
    }
    return Color.from(
      alpha: alpha,
      red: (red / alpha).clamp(0.0, 1.0),
      green: (green / alpha).clamp(0.0, 1.0),
      blue: (blue / alpha).clamp(0.0, 1.0),
    );
  }

  ColorFilter get filter => ColorFilter.matrix(<double>[
    keep,
    0,
    0,
    0,
    red * 255,
    0,
    keep,
    0,
    0,
    green * 255,
    0,
    0,
    keep,
    0,
    blue * 255,
    0,
    0,
    0,
    1,
    0,
  ]);
}

class MeadowLight {
  MeadowLight({
    required MeadowPalette palette,
    required double now,
    required this.landTop,
    required this.land,
  }) : night = palette.overlayAlpha > meadowLightFaint,
       nightCentre = palette.overlayCentre,
       nightColour = palette.overlayColour,
       nightCentreAlpha = palette.overlayCentreAlpha,
       nightAlpha = palette.overlayAlpha,
       sun = palette.sunPosition,
       sunColour = palette.sunColour,
       raysGlowAlpha = palette.raysGlowAlpha,
       rays = palette.raysOpacity > 0
           ? palette.raysOpacity * meadowRaysBreath(now)
           : 0;

  final double landTop;
  final MeadowLand land;
  final bool night;
  final Offset nightCentre;
  final Color nightColour;
  final double nightCentreAlpha;
  final double nightAlpha;
  final Offset sun;
  final Color sunColour;
  final double raysGlowAlpha;
  final double rays;

  bool shadesLike(MeadowLight other, Rect area) =>
      _shinesLike(other) &&
      ((rays - other.rays).abs() < _tintTolerance || !_raysTouch(area));

  bool castsLike(MeadowLight other) =>
      sun == other.sun &&
      sunColour == other.sunColour &&
      raysGlowAlpha == other.raysGlowAlpha;

  bool _shinesLike(MeadowLight other) =>
      night == other.night &&
      nightCentre == other.nightCentre &&
      nightColour == other.nightColour &&
      nightCentreAlpha == other.nightCentreAlpha &&
      nightAlpha == other.nightAlpha &&
      sun == other.sun &&
      sunColour == other.sunColour &&
      raysGlowAlpha == other.raysGlowAlpha &&
      landTop == other.landTop;

  bool _raysTouch(Rect area) =>
      area.overlaps(Rect.fromCircle(center: sun, radius: meadowRaysReach));

  MeadowTint at(Offset point) => vignette(point, early(point));

  MeadowTint onLand(Offset point) => vignette(point, _shaded(point, 1));

  MeadowTint early(Offset point) =>
      _shaded(point, night && point.dy >= landTop ? land(point) : 0);

  MeadowTint _shaded(Offset point, double land) {
    MeadowTint shade = MeadowTint.none;
    if (night && land > 0) {
      final double t = math.min(
        1,
        math.sqrt(
          math.pow((point.dx - nightCentre.dx) / meadowOverlayRadii.width, 2) +
              math.pow(
                (point.dy - nightCentre.dy) / meadowOverlayRadii.height,
                2,
              ),
        ),
      );
      final double alpha =
          (nightCentreAlpha + (nightAlpha - nightCentreAlpha) * t) * land;
      shade = shade.then(nightColour, alpha);
    }
    if (rays > 0) {
      shade = shade.then(sunColour, raysAt(point) * rays);
    }
    return shade;
  }

  MeadowTint vignette(Offset point, [MeadowTint shade = MeadowTint.none]) {
    final double v = math.sqrt(
      math.pow(
            (point.dx - meadowLightVignetteCentre.dx) /
                meadowLightVignetteRadii.width,
            2,
          ) +
          math.pow(
            (point.dy - meadowLightVignetteCentre.dy) /
                meadowLightVignetteRadii.height,
            2,
          ),
    );
    if (v <= meadowLightVignetteClearStop) {
      return shade;
    }
    final double alpha =
        meadowLightVignetteShade.a *
        math.min(
          1,
          (v - meadowLightVignetteClearStop) /
              (1 - meadowLightVignetteClearStop),
        );
    return shade.then(meadowLightVignetteShade, alpha);
  }

  double raysAt(Offset point) {
    final Offset d = point - sun;
    if (d.dx.abs() > meadowRaysReach || d.dy.abs() > meadowRaysReach) {
      return 0;
    }
    final double r = d.distance;
    final double degrees = (math.atan2(d.dy, d.dx) * 180 / math.pi + 90) % 360;
    final double wide = _conic(degrees, _beamFrom, _beamStops);
    final double fine = _conic(degrees, 0, _fineBeamStops);
    final double beam =
        (1 - (1 - wide) * (1 - fine)) * _raysMask(r) * sunColour.a;
    final double glow = r < _raysGlow
        ? (1 - r / _raysGlow) * _raysMask(r) * sunColour.a * raysGlowAlpha
        : 0;
    return glow + beam * (1 - glow);
  }
}

double _raysMask(double radius) => radius <= _raysInner
    ? radius / _raysInner
    : math.max(
        0.0,
        (meadowRaysReach - radius) / (meadowRaysReach - _raysInner),
      );

double _conic(double degrees, double from, List<(double, double)> stops) {
  final double period = stops.last.$1;
  final double local = (degrees - from) % period;
  for (int i = 0; i < stops.length - 1; i++) {
    final (double at, double alpha) = stops[i];
    final (double next, double nextAlpha) = stops[i + 1];
    if (local <= next) {
      return alpha + (nextAlpha - alpha) * (local - at) / (next - at);
    }
  }
  return stops.last.$2;
}
