import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_background.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/engine/meadow_item_lights.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/foundation.dart';

const Rect _world = Rect.fromLTWH(0, 0, meadowWorldWidth, meadowWorldHeight);
const double _ditherCell = 8;
const double _raysDetail = 1;
const double _coveredTo = 0.49;
const int _calmFrames = 8;
const int _bytesPerPixel = 4;

typedef MeadowPlacement = ({double ratio, Offset origin, bool rolls});
typedef MeadowLook = ({MeadowFrame frame, MeadowLight light});

class MeadowScreen {
  const MeadowScreen(this._read);

  final MeadowPlacement? Function() _read;

  MeadowPlacement? get placement => _read();
}

@immutable
class _Scenery {
  const _Scenery({
    required this.palette,
    required this.season,
    required this.scale,
    required this.drop,
    required this.top,
    required this.bottom,
  });

  final MeadowPalette palette;
  final SeasonMoment season;
  final double scale;
  final double drop;
  final double top;
  final double bottom;

  bool sharesRowsWith(_Scenery other) =>
      scale == other.scale &&
      drop == other.drop &&
      top == other.top &&
      bottom == other.bottom;

  bool isNear(_Scenery other) =>
      sharesRowsWith(other) &&
      season == other.season &&
      palette.isNear(other.palette);

  MeadowFrame on(MeadowFrame frame) =>
      frame.withPalette(palette, season: season);

  @override
  bool operator ==(Object other) =>
      other is _Scenery &&
      sharesRowsWith(other) &&
      season == other.season &&
      palette == other.palette;

  @override
  int get hashCode => Object.hash(palette, season, scale, drop, top, bottom);
}

class _Band {
  const _Band({required this.image, required this.area, required this.scenery});

  final Image image;
  final Rect area;
  final _Scenery scenery;

  int get bytes => image.width * image.height * _bytesPerPixel;
}

class _Rays {
  const _Rays({required this.image, required this.area, required this.light});

  final Image image;
  final Rect area;
  final MeadowLight light;

  bool covers(Rect needed) => area.expandToInclude(needed) == area;

  int get bytes => image.width * image.height * _bytesPerPixel;
}

class _Coming {
  const _Coming({
    required this.scenery,
    this.bands = const <_Band>[],
    this.rays,
  });

  final _Scenery scenery;
  final List<_Band> bands;
  final _Rays? rays;

  int get bytes =>
      (rays?.bytes ?? 0) +
      bands.fold(0, (int sum, _Band band) => sum + band.bytes);

  void dispose() {
    for (final _Band band in bands) {
      band.image.dispose();
    }
    rays?.image.dispose();
  }
}

class _Sight {
  const _Sight({
    required this.frame,
    required this.lightOf,
    required this.pixel,
    required this.visible,
    required this.rows,
  });

  final MeadowFrame frame;
  final MeadowLight Function(MeadowFrame frame) lightOf;
  final double pixel;
  final Rect visible;
  final List<Rect> rows;

  MeadowLook lookOf(_Scenery scenery) {
    final MeadowFrame shown = scenery.on(frame);
    return (frame: shown, light: lightOf(shown));
  }
}

class MeadowKeptBackground {
  MeadowKeptBackground({
    required this._background,
    required this._masks,
    required MeadowProgram rays,
  }) : _raysShader = MeadowShaderUniforms(rays.zeroedShader());

  final MeadowBackground _background;
  final MeadowMasks _masks;
  final MeadowShaderUniforms _raysShader;
  List<_Band?> _bands = const <_Band?>[];
  final MeadowItemLights lights = MeadowItemLights();
  _Rays? _rays;
  _Coming? _coming;
  _Scenery? _last;
  int _calm = 0;
  bool _stirred = false;
  int _imagesMade = 0;

  int get imagesMade => _imagesMade;

  int get heldBytes =>
      (_rays?.bytes ?? 0) +
      (_coming?.bytes ?? 0) +
      _bands.nonNulls.fold(0, (int sum, _Band band) => sum + band.bytes);

  void forget() {
    for (final _Band band in _bands.nonNulls) {
      band.image.dispose();
    }
    _bands = const <_Band?>[];
    _rays?.image.dispose();
    _rays = null;
    _dropComing();
    _last = null;
    _calm = 0;
    _stirred = false;
  }

  void dispose() {
    forget();
    _raysShader.shader.dispose();
  }

  MeadowLook? paint(
    Canvas canvas, {
    required MeadowFrame frame,
    required MeadowLight Function(MeadowFrame frame) lightOf,
    required MeadowPlacement placement,
    required double pixel,
    required Rect visible,
    required void Function(MeadowLook look) falls,
    required Rect feet,
  }) {
    final double scale = frame.viewport.scale * placement.ratio;
    final Offset offset = frame.viewport.offset * placement.ratio;
    final _Scenery scenery = _Scenery(
      palette: frame.palette,
      season: frame.season,
      scale: scale,
      drop: offset.dy,
      top: visible.top,
      bottom: visible.bottom,
    );
    final _Scenery? last = _last;
    final bool changed = scenery != last;
    _stirred = changed ? _calm < _calmFrames : _stirred && _calm < _calmFrames;
    _calm = changed ? 0 : _calm + 1;
    _last = scenery;
    if (last == null || !scenery.sharesRowsWith(last)) {
      _dropComing();
      return null;
    }
    final _Sight sight = _Sight(
      frame: frame,
      lightOf: lightOf,
      pixel: pixel,
      visible: visible,
      rows: _rowsOf(visible, scale, offset),
    );
    final List<_Band?> held = <_Band?>[
      for (int i = 0; i < sight.rows.length; i++)
        if (i < _bands.length) _usable(_bands[i], scenery, placement) else null,
    ];
    if (!placement.rolls && (_stirred || changed && held.contains(null))) {
      return null;
    }
    final _Scenery shown = placement.rolls
        ? _roll(sight, scenery, held)
        : scenery;
    final MeadowLook look = sight.lookOf(shown);
    _refresh(canvas, sight, shown, look, placement);
    _background.paintClouds(
      canvas,
      masks: _masks,
      frame: look.frame,
      visible: visible,
    );
    _paintRays(canvas, look.light);
    final Offset origin = placement.origin + offset;
    _paintFalls(
      canvas,
      falls: () => falls(look),
      feet: feet.intersect(visible),
      visible: visible,
      row: (double y) =>
          ((y * scale + origin.dy).floorToDouble() - origin.dy) / scale,
      prepare: () => _prepare(
        sight,
        look,
        MeadowBackgroundPart.values.toSet(),
        live: true,
      ),
      shooting: _background.shootingArea(look.frame)?.intersect(visible),
    );
    return look;
  }

  _Scenery _roll(_Sight sight, _Scenery scenery, List<_Band?> held) {
    final bool whole = !held.contains(null);
    final _Scenery? showing = held.first?.scenery;
    if (_coming == null && (!whole || showing != scenery)) {
      _coming = _Coming(scenery: scenery);
    }
    final _Coming? coming = _coming;
    if (coming == null) {
      return scenery;
    }
    final MeadowLook look = sight.lookOf(coming.scenery);
    final int from = coming.bands.length;
    final int end = whole ? from + 1 : sight.rows.length;
    _prepare(
      sight,
      look,
      _partsIn(sight.rows.getRange(from, math.min(end + 1, sight.rows.length))),
      live: false,
      coming: true,
    );
    final _Coming grown = _Coming(
      scenery: coming.scenery,
      bands: <_Band>[
        ...coming.bands,
        for (int i = from; i < end; i++) _bandOf(sight.rows[i], coming.scenery),
      ],
      rays: coming.rays ?? _raysOf(look.light, sight.visible),
    );
    if (grown.bands.length < sight.rows.length) {
      _coming = grown;
      return showing ?? scenery;
    }
    for (final _Band band in _bands.nonNulls) {
      band.image.dispose();
    }
    _rays?.image.dispose();
    _background.showComing();
    _coming = null;
    _bands = grown.bands;
    _rays = grown.rays;
    return grown.scenery;
  }

  void _dropComing() {
    final _Coming? coming = _coming;
    if (coming == null) {
      return;
    }
    coming.dispose();
    _coming = null;
    _background.dropComing();
  }

  void _refresh(
    Canvas canvas,
    _Sight sight,
    _Scenery shown,
    MeadowLook look,
    MeadowPlacement placement,
  ) {
    final List<Rect> rows = sight.rows;
    final double scale = shown.scale;
    if (_bands.length != rows.length) {
      for (final _Band band in _bands.nonNulls) {
        band.image.dispose();
      }
      _bands = List<_Band?>.filled(rows.length, null);
    }
    final List<_Band?> bands = <_Band?>[
      for (final _Band? band in _bands) _usable(band, shown, placement),
    ];
    final int? next = _coming == null ? _nextOf(bands, rows, shown) : null;
    final List<Rect> drawn = <Rect>[
      for (int i = 0; i < rows.length; i++)
        if (i == next) rows[i] else ..._gapsOf(bands[i], rows[i], scale),
    ];
    if (drawn.isNotEmpty) {
      _prepare(sight, look, _partsIn(drawn), live: false);
    }
    if (next != null) {
      final _Band band = _bandOf(rows[next], shown);
      _bands[next]?.image.dispose();
      _bands = <_Band?>[
        for (int i = 0; i < rows.length; i++) i == next ? band : _bands[i],
      ];
      bands[next] = band;
    }
    _holdRays(look.light, sight.visible);
    for (int i = 0; i < rows.length; i++) {
      for (final Rect gap in _gapsOf(bands[i], rows[i], scale)) {
        _background.draw(canvas, _masks, gap);
      }
    }
    final Offset origin =
        placement.origin + sight.frame.viewport.offset * placement.ratio;
    for (final _Band band in bands.nonNulls) {
      final Offset at = band.area.topLeft * scale + origin;
      final Offset snapped =
          (Offset(at.dx.roundToDouble(), at.dy.roundToDouble()) - origin) /
          scale;
      canvas.drawImageRect(
        band.image,
        _whole(band.image),
        snapped & (_sizeOf(band.image) / scale),
        Paint()
          ..filterQuality = FilterQuality.none
          ..isAntiAlias = false,
      );
    }
  }

  void _prepare(
    _Sight sight,
    MeadowLook look,
    Set<MeadowBackgroundPart> parts, {
    required bool live,
    bool coming = false,
  }) => _background.prepare(
    masks: _masks,
    frame: look.frame,
    light: look.light,
    pixel: sight.pixel,
    visible: sight.visible,
    parts: parts,
    live: live,
    coming: coming,
  );

  Set<MeadowBackgroundPart> _partsIn(Iterable<Rect> areas) =>
      <MeadowBackgroundPart>{
        for (final MeadowBackgroundPart part in MeadowBackgroundPart.values)
          if (areas.any(_background.areaOf(part, _masks).overlaps)) part,
      };

  _Band? _usable(_Band? band, _Scenery scenery, MeadowPlacement placement) =>
      band != null &&
          (placement.rolls
              ? scenery.sharesRowsWith(band.scenery)
              : scenery.isNear(band.scenery))
      ? band
      : null;

  List<Rect> _rowsOf(Rect visible, double scale, Offset offset) {
    final double top = (visible.top * scale + offset.dy).floorToDouble();
    final double bottom = (visible.bottom * scale + offset.dy).ceilToDouble();
    final double left = (visible.left * scale + offset.dx).floorToDouble();
    final double right = (visible.right * scale + offset.dx).ceilToDouble();
    double cell(double y) =>
        ((y - top) / _ditherCell).roundToDouble() * _ditherCell + top;
    final double land = (_background.landRect(_masks).top * scale + offset.dy)
        .clamp(top, bottom);
    final List<double> cuts = <double>{
      top,
      cell((top + land) / 2),
      cell(land),
      cell(land + (bottom - land) / 3),
      cell(land + (bottom - land) * 2 / 3),
      bottom,
    }.toList()..sort();
    return <Rect>[
      for (int i = 1; i < cuts.length; i++)
        Rect.fromLTRB(
          (left - offset.dx) / scale,
          (cuts[i - 1] - offset.dy) / scale,
          (right - offset.dx) / scale,
          (cuts[i] - offset.dy) / scale,
        ),
    ];
  }

  int? _nextOf(List<_Band?> shown, List<Rect> rows, _Scenery scenery) {
    final List<double> wants = <double>[
      for (int i = 0; i < rows.length; i++) _want(shown[i], rows[i], scenery),
    ];
    final double most = wants.reduce(math.max);
    return most > 0 ? wants.indexOf(most) : null;
  }

  double _want(_Band? band, Rect row, _Scenery scenery) => band == null
      ? double.infinity
      : band.scenery != scenery
      ? row.width
      : _gapsOf(
          band,
          row,
          scenery.scale,
        ).fold(0, (double sum, Rect gap) => sum + gap.width);

  List<Rect> _gapsOf(_Band? band, Rect row, double scale) {
    if (band == null ||
        band.area.left >= row.right ||
        band.area.right <= row.left) {
      return <Rect>[row];
    }
    final double slack = _coveredTo / scale;
    final double lap = 1 / scale;
    return <Rect>[
      if (band.area.left - row.left > slack)
        Rect.fromLTRB(row.left, row.top, band.area.left + lap, row.bottom),
      if (row.right - band.area.right > slack)
        Rect.fromLTRB(band.area.right - lap, row.top, row.right, row.bottom),
    ];
  }

  _Band _bandOf(Rect row, _Scenery scenery) {
    final double scale = scenery.scale;
    final PictureRecorder recorder = PictureRecorder();
    final Canvas canvas = Canvas(recorder)
      ..scale(scale)
      ..translate(-row.left, -row.top);
    _background.draw(canvas, _masks, row);
    return _Band(
      image: _imageOf(
        recorder,
        (row.width * scale).round(),
        (row.height * scale).round(),
      ),
      area: row,
      scenery: scenery,
    );
  }

  Image _imageOf(PictureRecorder recorder, int width, int height) {
    final Picture picture = recorder.endRecording();
    final Image image = picture.toImageSync(width, height);
    picture.dispose();
    _imagesMade++;
    return image;
  }

  Rect _raysArea(MeadowLight light, Rect within) => Rect.fromCircle(
    center: light.sun,
    radius: meadowRaysReach,
  ).intersect(within);

  void _castRays(Canvas canvas, MeadowLight light, Rect area) {
    _raysShader
      ..vec4('uSun', light.sun.dx, light.sun.dy, 1, light.raysGlowAlpha)
      ..colour('uSunColour', light.sunColour)
      ..vignette();
    canvas.drawRect(
      area,
      Paint()
        ..shader = _raysShader.shader
        ..isAntiAlias = false,
    );
  }

  void _holdRays(MeadowLight light, Rect visible) {
    final _Rays? held = _rays;
    final Rect needed = _raysArea(light, visible);
    final bool isNeeded = light.rays > 0 && !needed.isEmpty;
    if (held != null &&
        held.light.castsLike(light) &&
        (!isNeeded || held.covers(needed))) {
      return;
    }
    held?.image.dispose();
    _rays = isNeeded ? _raysOf(light, _world) : null;
  }

  _Rays? _raysOf(MeadowLight light, Rect within) {
    final Rect area = _raysArea(light, within);
    if (light.rays <= 0 || area.isEmpty) {
      return null;
    }
    final int width = (area.width * _raysDetail).ceil();
    final int height = (area.height * _raysDetail).ceil();
    final PictureRecorder recorder = PictureRecorder();
    final Canvas canvas = Canvas(recorder)
      ..scale(width / area.width, height / area.height)
      ..translate(-area.left, -area.top);
    _castRays(canvas, light, area);
    return _Rays(
      image: _imageOf(recorder, width, height),
      area: area,
      light: light,
    );
  }

  void _paintRays(Canvas canvas, MeadowLight light) {
    final _Rays? rays = _rays;
    if (rays == null || light.rays <= 0) {
      return;
    }
    canvas.drawImageRect(
      rays.image,
      _whole(rays.image),
      rays.area,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, math.min(1, light.rays))
        ..filterQuality = FilterQuality.low
        ..isAntiAlias = false,
    );
  }

  void _paintFalls(
    Canvas canvas, {
    required VoidCallback falls,
    required Rect feet,
    required Rect visible,
    required double Function(double y) row,
    required VoidCallback prepare,
    required Rect? shooting,
  }) {
    final bool shoots = shooting != null && !shooting.isEmpty;
    if (shoots || !feet.isEmpty) {
      prepare();
    }
    if (shoots) {
      _background.drawPart(canvas, MeadowBackgroundPart.sky, _masks, shooting);
    }
    if (feet.isEmpty) {
      falls();
      return;
    }
    final double split = row(_background.landRect(_masks).top);
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(visible.left, visible.top, visible.right, split),
        doAntiAlias: false,
      );
    falls();
    canvas.restore();
    final Rect foot = Rect.fromLTRB(feet.left, split, feet.right, feet.bottom);
    _background.drawPart(canvas, MeadowBackgroundPart.sky, _masks, foot);
    canvas
      ..save()
      ..clipRect(foot, doAntiAlias: false);
    falls();
    canvas.restore();
    _background.drawPart(canvas, MeadowBackgroundPart.land, _masks, foot);
  }
}

Rect _whole(Image image) => Offset.zero & _sizeOf(image);

Size _sizeOf(Image image) =>
    Size(image.width.toDouble(), image.height.toDouble());
