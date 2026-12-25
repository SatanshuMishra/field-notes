import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_scene_density.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' hide Gradient;
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_stage_harness.dart';

const double _latitude = 53.55;
const double _longitude = -113.4667;
const int _countLevels = 255;
const Color _oneLevelColour = Color.fromARGB(1, 255, 255, 255);
final Shader _oneLevel = Gradient.linear(
  Offset.zero,
  const Offset(1, 0),
  <Color>[_oneLevelColour, _oneLevelColour],
);

typedef _Window = ({Size box, double ratio, TargetPlatform platform});

const _Window _desktop1080 = (
  box: Size(1920, 1080),
  ratio: 1,
  platform: TargetPlatform.macOS,
);
const _Window _desktop4k = (
  box: Size(3840, 2160),
  ratio: 1,
  platform: TargetPlatform.macOS,
);
const _Window _phone = (
  box: Size(360, 800),
  ratio: 3,
  platform: TargetPlatform.android,
);

final SkyScene _noon = skySceneAt(
  DateTime.utc(2026, 9, 28, 18),
  _latitude,
  _longitude,
);
final SkyScene _midnight = skySceneAt(
  DateTime.utc(2026, 9, 29, 6),
  _latitude,
  _longitude,
);

class MeadowFillCanvas implements Canvas {
  MeadowFillCanvas(this.window)
    : _transforms = <Matrix4>[Matrix4.identity()],
      _clips = <Rect>[Offset.zero & window];

  final Size window;
  final List<Matrix4> _transforms;
  final List<Rect> _clips;
  final PictureRecorder _meshes = PictureRecorder();
  late final Canvas _meshCanvas = Canvas(_meshes, Offset.zero & window);
  double _filled = 0;

  Matrix4 get _transform => _transforms.last;

  Rect get _clip => _clips.last;

  double _cover(Rect local, {double shape = 1}) {
    final Rect hit = MatrixUtils.transformRect(
      _transform,
      local,
    ).intersect(_clip);
    if (hit.width <= 0 || hit.height <= 0) {
      return 0;
    }
    return hit.width * hit.height * shape;
  }

  void _add(double area) {
    _filled += area;
  }

  Future<double> screens() async {
    final Picture picture = _meshes.endRecording();
    final Image image = picture.toImageSync(
      window.width.round(),
      window.height.round(),
    );
    picture.dispose();
    try {
      final ByteData data = (await image.toByteData(
        format: ImageByteFormat.rawRgba,
      ))!;
      final Uint8List bytes = data.buffer.asUint8List();
      int counted = 0;
      for (int i = 3; i < bytes.length; i += 4) {
        counted += bytes[i];
      }
      expect(
        bytes.any((int value) => value == _countLevels),
        isFalse,
        reason: 'a pixel was covered by more meshes than the count can hold',
      );
      return (_filled + counted) / (window.width * window.height);
    } finally {
      image.dispose();
    }
  }

  @override
  void save() {
    _transforms.add(_transform.clone());
    _clips.add(_clip);
  }

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    _add(bounds == null ? _clip.width * _clip.height : _cover(bounds));
    save();
  }

  @override
  void restore() {
    if (_transforms.length > 1) {
      _transforms.removeLast();
      _clips.removeLast();
    }
  }

  @override
  void restoreToCount(int count) {
    while (_transforms.length > math.max(1, count)) {
      restore();
    }
  }

  @override
  int getSaveCount() => _transforms.length;

  @override
  void translate(double dx, double dy) =>
      _transform.translateByDouble(dx, dy, 0, 1);

  @override
  void scale(double sx, [double? sy]) =>
      _transform.scaleByDouble(sx, sy ?? sx, 1, 1);

  @override
  void rotate(double radians) => _transform.rotateZ(radians);

  @override
  void skew(double sx, double sy) {
    _transform.multiply(
      Matrix4.identity()
        ..setEntry(0, 1, sx)
        ..setEntry(1, 0, sy),
    );
  }

  @override
  void transform(Float64List matrix4) =>
      _transform.multiply(Matrix4.fromFloat64List(matrix4));

  @override
  Float64List getTransform() => Float64List.fromList(_transform.storage);

  @override
  void clipRect(
    Rect rect, {
    ClipOp clipOp = ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    if (clipOp == ClipOp.intersect) {
      _clips[_clips.length - 1] = _clip.intersect(
        MatrixUtils.transformRect(_transform, rect),
      );
    }
  }

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      clipRect(path.getBounds());

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      clipRect(rrect.outerRect);

  @override
  Rect getDestinationClipBounds() => _clip;

  @override
  void drawPaint(Paint paint) => _add(_clip.width * _clip.height);

  @override
  void drawColor(Color color, BlendMode blendMode) =>
      _add(_clip.width * _clip.height);

  @override
  void drawRect(Rect rect, Paint paint) => _add(_cover(rect));

  @override
  void drawRRect(RRect rrect, Paint paint) => _add(_cover(rrect.outerRect));

  @override
  void drawPath(Path path, Paint paint) => _add(_cover(path.getBounds()));

  @override
  void drawOval(Rect rect, Paint paint) =>
      _add(_cover(rect, shape: math.pi / 4));

  @override
  void drawCircle(Offset c, double radius, Paint paint) => _add(
    _cover(
      Rect.fromCircle(center: c, radius: radius),
      shape: math.pi / 4,
    ),
  );

  @override
  void drawImage(Image image, Offset offset, Paint paint) => _add(
    _cover(offset & Size(image.width.toDouble(), image.height.toDouble())),
  );

  @override
  void drawImageRect(Image image, Rect src, Rect dst, Paint paint) =>
      _add(_cover(dst));

  @override
  void drawParagraph(Paragraph paragraph, Offset offset) =>
      _add(_cover(offset & Size(paragraph.longestLine, paragraph.height)));

  @override
  void drawVertices(Vertices vertices, BlendMode blendMode, Paint paint) {
    _meshCanvas
      ..save()
      ..clipRect(_clip)
      ..transform(_transform.storage)
      ..drawVertices(
        vertices,
        BlendMode.src,
        Paint()
          ..shader = _oneLevel
          ..blendMode = BlendMode.plus
          ..isAntiAlias = false,
      )
      ..restore();
  }

  double _sprites(Float32List transforms, Float32List rects) {
    double total = 0;
    for (int i = 0; i < rects.length ~/ 4; i++) {
      final double w = rects[i * 4 + 2] - rects[i * 4];
      final double h = rects[i * 4 + 3] - rects[i * 4 + 1];
      final double scos = transforms[i * 4];
      final double ssin = transforms[i * 4 + 1];
      final double tx = transforms[i * 4 + 2];
      final double ty = transforms[i * 4 + 3];
      final List<Offset> corners = <Offset>[
        for (final Offset at in <Offset>[
          Offset.zero,
          Offset(w, 0),
          Offset(0, h),
          Offset(w, h),
        ])
          MatrixUtils.transformPoint(
            _transform,
            Offset(
              scos * at.dx - ssin * at.dy + tx,
              ssin * at.dx + scos * at.dy + ty,
            ),
          ),
      ];
      final Rect box = Rect.fromLTRB(
        corners.map((Offset o) => o.dx).reduce(math.min),
        corners.map((Offset o) => o.dy).reduce(math.min),
        corners.map((Offset o) => o.dx).reduce(math.max),
        corners.map((Offset o) => o.dy).reduce(math.max),
      );
      final Rect hit = box.intersect(_clip);
      if (hit.width > 0 && hit.height > 0) {
        total += hit.width * hit.height;
      }
    }
    return total;
  }

  @override
  void drawRawAtlas(
    Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => _add(_sprites(rstTransforms, rects));

  @override
  void drawAtlas(
    Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => _add(
    _sprites(
      Float32List.fromList(<double>[
        for (final RSTransform t in transforms) ...<double>[
          t.scos,
          t.ssin,
          t.tx,
          t.ty,
        ],
      ]),
      Float32List.fromList(<double>[
        for (final Rect r in rects) ...<double>[
          r.left,
          r.top,
          r.right,
          r.bottom,
        ],
      ]),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError(
    'the fill canvas does not count ${invocation.memberName}',
  );
}

Future<double> _fillOf(
  MeadowPrograms programs,
  _Window window,
  SkyScene sky,
) async {
  final MeadowYear year = meadowLeapYear();
  final int seed = meadowSeed(meadowStageKey, 2028);
  final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
  final MeadowEngine engine = MeadowEngine(
    terrain: terrain,
    plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
    grass: buildMeadowGrass(seed: seed, terrain: terrain),
    density: meadowSceneDensity(
      box: window.box,
      devicePixelRatio: window.ratio,
      cover: true,
      platform: window.platform,
    ),
    programs: programs,
  )..buildAll();
  try {
    final MeadowFillCanvas canvas = MeadowFillCanvas(window.box * window.ratio);
    canvas.scale(window.ratio);
    engine.paint(
      canvas,
      window.box,
      MeadowFrame(
        palette: MeadowPalette.from(
          sky: sky,
          morning: false,
          heavyShare: year.heavyShare,
        ),
        viewport: MeadowViewport.resolve(
          box: window.box,
          cover: true,
          focusX: terrain.sky.focusX,
        ),
        time: 0,
        animate: false,
        growthPoint: year.limit,
        mode: MeadowSceneMode.full,
      ),
    );
    return await canvas.screens();
  } finally {
    engine.dispose();
  }
}

void main() {
  test(
    'a frame fills at most half of what the meadow filled before the rebuild',
    () async {
      final MeadowPrograms programs = await MeadowPrograms.load();
      final List<(String, _Window, SkyScene, double)> cases =
          <(String, _Window, SkyScene, double)>[
            ('desktop_1080 noon', _desktop1080, _noon, 4.18),
            ('desktop_4k noon', _desktop4k, _noon, 4.14),
            ('desktop_4k midnight', _desktop4k, _midnight, 4.90),
            ('phone noon', _phone, _noon, 3.73),
          ];
      for (final (String name, _Window window, SkyScene sky, double limit)
          in cases) {
        final double screens = await _fillOf(programs, window, sky);
        printOnFailure('$name fills ${screens.toStringAsFixed(3)} screens');
        expect(screens, lessThanOrEqualTo(limit), reason: name);
      }
    },
    timeout: Timeout.none,
  );
}
