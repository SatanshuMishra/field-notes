import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/design/tokens/typography.dart';
import 'package:field_notes/features/garden/engine/meadow_atlas.dart';
import 'package:field_notes/features/garden/engine/meadow_background.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_creature_art.dart';
import 'package:field_notes/features/garden/render/meadow_motion.dart';
import 'package:field_notes/features/garden/render/meadow_plant_atlas.dart';
import 'package:field_notes/features/garden/scene/meadow_ambience.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart'
    hide MeadowRange;
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/rendering.dart';

const double meadowEngineDimmedOpacity = 0.2;
const double meadowEngineSpotRadius = 26;

const double _spotReach = meadowEngineSpotRadius * math.sqrt2;
const double _meshStep = 48;
const int _plantCells = 2;
const double _pocketStop = 0.68;
const double _fallStop = 0.7;
const Offset _lakeMistCentre = Offset(0.5, 0.55);
const Size _lakeMistRadii = Size(0.5, 0.45);
const Offset _fallMistCentre = Offset(0.5, 0.7);
const double _fallMistOpacity = 0.45;
const double _fallMistFog = 0.5;
const double _ringRadiusX = 3.1;
const double _ringRadiusY = 0.72;
const double _ringLift = 1.2;
const double _ringStroke = 0.7;
const double _ringAlpha = 0.75;
const double _dropletAlpha = 0.9;
const double _puffAlpha = 0.55;
const double _puffSquash = 0.55;
const double _puffLift = 2;
const int _ringSegments = 40;
const int _puffSegments = 24;
const int _dropletSegments = 12;
const double _captionLeft = 22;
const double _captionBottom = 16;
const double _captionSize = 19;
const double _creatureReach = 1.5;
const Color _spotLight = Color.fromRGBO(255, 246, 220, 0.45);
const BlendMode meadowTintMode = BlendMode.dstATop;
const int _grassStride = 50;
const int _snowflakes = 150;
const int _petals = 36;
const int _leaves = 40;
const int _kindStride = 1000;
const int _fleckSegments = 8;
const double _fallingLoop = meadowWorldHeight + 24;
const double _fallingTop = 12;
const double _capWidth = 5.2;
const double _capHeight = 2.3;
const double _capLift = 2.6;
const double _capAlpha = 0.95;
const Color _petalColour = Color.fromRGBO(247, 196, 214, 0.95);
const Color _leafGold = Color.fromRGBO(222, 156, 52, 0.95);
const Color _leafRust = Color.fromRGBO(196, 98, 40, 0.95);

enum _Falling { snowflake, petal, leaf }

class _Fleck {
  const _Fleck({
    required this.x,
    required this.y,
    required this.speed,
    required this.sway,
    required this.pace,
    required this.phase,
    required this.size,
    required this.spin,
    required this.tone,
  });

  factory _Fleck.of(MeadowRandom random, _Falling kind) {
    final (double low, double high) = switch (kind) {
      _Falling.snowflake => (14.0, 28.0),
      _Falling.petal => (9.0, 17.0),
      _Falling.leaf => (16.0, 30.0),
    };
    return _Fleck(
      x: random.next() * meadowWorldWidth,
      y: random.next() * _fallingLoop,
      speed: low + random.next() * (high - low),
      sway: 5 + random.next() * 12,
      pace: 0.25 + random.next() * 0.5,
      phase: random.next() * 2 * math.pi,
      size: switch (kind) {
        _Falling.snowflake => 1.0 + random.next() * 1.3,
        _Falling.petal => 1.8 + random.next() * 0.9,
        _Falling.leaf => 2.2 + random.next() * 1.1,
      },
      spin: (random.next() - 0.5) * 3,
      tone: random.next(),
    );
  }

  final double x;
  final double y;
  final double speed;
  final double sway;
  final double pace;
  final double phase;
  final double size;
  final double spin;
  final double tone;

  Offset at(double now) => Offset(
    x + sway * math.sin(pace * now * 2 * math.pi + phase),
    (y + speed * now) % _fallingLoop - _fallingTop,
  );
}

class MeadowSprites {
  MeadowSprites({
    required this.terrain,
    required this.plants,
    required this.masks,
    required this.atlas,
    required this.creatures,
    required this.order,
    required ui.FragmentProgram background,
    required ui.FragmentProgram light,
  }) : _backgroundProgram = background,
       _lightProgram = light;

  final MeadowTerrain terrain;
  final MeadowPlants plants;
  final MeadowMasks masks;
  final MeadowPlantAtlas atlas;
  final MeadowCreatureArt creatures;
  final MeadowItemOrder order;
  final ui.FragmentProgram _backgroundProgram;
  final ui.FragmentProgram _lightProgram;
  final List<MeadowShaderUniforms> _fallShaders = <MeadowShaderUniforms>[];
  final List<MeadowShaderUniforms> _mistShaders = <MeadowShaderUniforms>[];
  final Map<ui.Image, ui.ImageShader> _imageShaders =
      <ui.Image, ui.ImageShader>{};
  late final Path _water = masks.waterPath;
  late final Map<MeadowGrassMasks, int> _grassIndex =
      Map<MeadowGrassMasks, int>.identity()..addAll(<MeadowGrassMasks, int>{
        for (int i = 0; i < masks.grass.length; i++) masks.grass[i]: i,
      });
  late final Map<MeadowSlabMasks, int> _slabIndex =
      Map<MeadowSlabMasks, int>.identity()..addAll(<MeadowSlabMasks, int>{
        for (int i = 0; i < masks.trees.length; i++) masks.trees[i]: i,
      });
  late final Map<_Falling, List<_Fleck>> _flecks = <_Falling, List<_Fleck>>{
    for (final _Falling kind in _Falling.values)
      kind: List<_Fleck>.unmodifiable(<_Fleck>[
        for (int i = 0; i < _fullNumber(kind); i++)
          _Fleck.of(
            MeadowRandom(
              meadowItemSeed(
                terrain.seed,
                meadowFallingPart + kind.index * _kindStride + i,
              ),
            ),
            kind,
          ),
      ]),
  };
  _Caption? _caption;
  int _mistUsed = 0;

  void dispose() {
    for (final MeadowShaderUniforms uniforms in <MeadowShaderUniforms>[
      ..._fallShaders,
      ..._mistShaders,
    ]) {
      uniforms.shader.dispose();
    }
    _fallShaders.clear();
    _mistShaders.clear();
    for (final ui.ImageShader shader in _imageShaders.values) {
      shader.dispose();
    }
    _imageShaders.clear();
  }

  void beginFrame() {
    _mistUsed = 0;
  }

  void paintFalls(
    Canvas canvas,
    MeadowFrame frame,
    MeadowLight light,
    double pixel,
  ) {
    final MeadowPalette palette = frame.palette;
    final List<MeadowFallMasks> falls = masks.falls;
    while (_fallShaders.length < falls.length) {
      final MeadowShaderUniforms uniforms = MeadowShaderUniforms(
        _backgroundProgram.fragmentShader(),
      );
      meadowBindMasks(uniforms.shader, masks);
      _fallShaders.add(uniforms);
    }
    for (int i = 0; i < falls.length; i++) {
      final MeadowFallMasks fall = falls[i];
      final MeadowShaderUniforms body = _fallShaders[i];
      body.shader.setImageSampler(
        6,
        fall.body.image,
        filterQuality: FilterQuality.low,
      );
      body
        ..vec4('uFrame', pixel, 2, 0, 0)
        ..rect('uGroundRect', fall.body.rect)
        ..vec4(
          'uWaterInfo',
          0,
          fall.body.image.width.toDouble(),
          fall.body.image.height.toDouble(),
          0,
        )
        ..colour('uLk1', palette.wf)
        ..colour('uLk2', palette.wfHi)
        ..light(light, masks.mountainRect);
      canvas.drawRect(
        fall.body.rect,
        Paint()
          ..shader = body.shader
          ..isAntiAlias = false,
      );
      final MeadowTint shade = light.at(fall.fall.bounds.center);
      final Color streakColour = shade.onColour(palette.wfHi);
      for (final MeadowStreakMask streak in fall.streaks) {
        final ui.Vertices strip = streak.tinted(streakColour);
        try {
          canvas.drawVertices(
            strip,
            BlendMode.modulate,
            Paint()
              ..shader = streak.shaderAt(
                frame.animate ? frame.time : -streak.delay,
              )
              ..filterQuality = FilterQuality.low,
          );
        } finally {
          strip.dispose();
        }
      }
      final MeadowTint poolShade = light.at(fall.pool.rect.center);
      canvas.drawImageRect(
        fall.pool.image,
        fall.pool.source,
        fall.pool.rect,
        Paint()
          ..colorFilter = ColorFilter.mode(
            poolShade.onColour(palette.wfHi),
            BlendMode.srcIn,
          )
          ..filterQuality = FilterQuality.low,
      );
      _paintRings(canvas, frame, fall.fall, poolShade);
    }
  }

  void paintWaterMarks(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    final MeadowPalette palette = frame.palette;
    final MeadowGroundDressing ground = terrain.ground;
    final List<_Mark> marks = <_Mark>[];
    final double glintOpacity = palette.glintO;
    final double now = frame.now;
    if (glintOpacity > meadowLightFaint) {
      final Offset shift = Offset(palette.glintX, 0);
      marks.add(
        _Mark(
          oval: _ovalOf(ground.glare, shift: shift),
          colour: palette.glintC,
          opacity: glintOpacity * MeadowGroundDressing.glareOpacity,
        ),
      );
      for (final MeadowGlint glint in ground.glints) {
        final double opacity =
            glintOpacity *
            meadowGlint(
              now,
              period: glint.period,
              phase: frame.phase(glint.phase),
            );
        if (opacity > meadowLightFaint) {
          marks.add(
            _Mark(
              oval: _ovalOf(glint.ellipse, shift: shift),
              colour: palette.glintC,
              opacity: opacity,
            ),
          );
        }
      }
    }
    for (final MeadowRipple ripple in ground.ripples) {
      final ({double scale, double opacity}) pose = meadowRipple(
        now,
        period: ripple.period,
        phase: frame.phase(ripple.phase),
      );
      if (pose.opacity > meadowLightFaint) {
        marks.add(
          _Mark(
            oval: _ovalOf(ripple.ellipse, scale: pose.scale),
            colour: palette.flowC,
            opacity: pose.opacity,
            stroke: MeadowRipple.strokeWidth * pose.scale,
          ),
        );
      }
    }
    for (final MeadowFlowMark flow in ground.flows) {
      final ({double shift, double opacity}) pose = meadowFlow(
        now,
        period: flow.period,
        phase: frame.phase(flow.phase),
      );
      final double opacity = palette.flowO * pose.opacity;
      if (opacity > meadowLightFaint) {
        marks.add(
          _Mark(
            oval: _ovalOf(flow.ellipse, shift: Offset(0, pose.shift)),
            colour: palette.flowC,
            opacity: opacity,
          ),
        );
      }
    }
    if (marks.isEmpty) {
      return;
    }
    canvas
      ..save()
      ..clipPath(_water);
    for (final _Mark mark in marks) {
      final double? stroke = mark.stroke;
      final Color colour = light
          .at(mark.oval.center)
          .onColour(mark.colour)
          .withValues(alpha: mark.colour.a * mark.opacity);
      canvas.drawOval(
        mark.oval,
        Paint()
          ..color = colour
          ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = stroke ?? 0,
      );
    }
    canvas.restore();
  }

  void paintMist(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    final MeadowPalette palette = frame.palette;
    final double now = frame.now;
    final Rect lake = terrain.sky.lakeMist.shift(
      Offset(meadowMistDrift(now, period: meadowLakeMistPeriod), 0),
    );
    _paintGlow(
      canvas,
      light,
      box: lake,
      centre: _pointIn(lake, _lakeMistCentre),
      radii: Size(
        lake.width * _lakeMistRadii.width,
        lake.height * _lakeMistRadii.height,
      ),
      colour: palette.fog,
      stop: 1,
      opacity: palette.fogL,
    );
    final double fallDrift = meadowMistDrift(now, period: meadowFallMistPeriod);
    for (final MeadowFallMasks fall in masks.falls) {
      final Rect box = fall.fall.mist.shift(Offset(fallDrift, 0));
      final Offset centre = _pointIn(box, _fallMistCentre);
      _paintGlow(
        canvas,
        light,
        box: box,
        centre: centre,
        radii: _farthestCorner(box, centre),
        colour: palette.fog,
        stop: _fallStop,
        opacity: _fallMistOpacity + palette.fogL * _fallMistFog,
      );
      _paintSpray(canvas, frame, fall.fall, light);
    }
  }

  void paintItems(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    final MeadowSeasonTurn turn = MeadowSeasonTurn(frame.season);
    for (final MeadowItem item in order.itemsFor(frame.heaviest)) {
      switch (item) {
        case MeadowGrassItem(:final MeadowGrassMasks band):
          _paintGrass(canvas, frame, band, light, turn);
        case MeadowSlabItem(:final MeadowSlabMasks slab):
          final int index = _slabIndex[slab] ?? 0;
          for (int i = 0; i < slab.pieces.length; i++) {
            _drawLit(
              canvas,
              slab.pieces[i],
              light,
              1,
              _identity,
              shift: turn.isPlain
                  ? MeadowSeasonShift.identity
                  : turn.foliageAt(
                      seasonOrder(
                        terrain.seed,
                        meadowSlabPart + index * meadowSlabStride + i,
                      ),
                    ),
            );
          }
        case MeadowPlantRun(:final List<MeadowPlant> run):
          _paintPlants(canvas, frame, run, light, turn);
        case MeadowPocketItem(:final MeadowMistPocket pocket):
          _paintPocket(canvas, frame, pocket, light);
        case MeadowSpruceItem(:final MeadowSpruceMask spruce):
          _paintSpruce(canvas, frame, spruce, light, turn);
      }
    }
  }

  void paintFalling(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    if (meadowSeasonIsPlain(frame.season)) {
      return;
    }
    final SeasonLife life = seasonLife(frame.season, night: light.night);
    final _VertexBatch batch = _VertexBatch();
    final double feather = 1 / frame.viewport.scale;
    final double now = frame.now;
    for (final _Falling kind in _Falling.values) {
      final double share = switch (kind) {
        _Falling.snowflake => life.snowflakes,
        _Falling.petal => life.petals,
        _Falling.leaf => life.leaves,
      };
      final List<_Fleck> flecks = _flecks[kind]!;
      final int count = (flecks.length * share.clamp(0.0, 1.0)).round();
      for (int i = 0; i < count; i++) {
        final _Fleck fleck = flecks[i];
        final Offset at = fleck.at(now);
        final Color colour = switch (kind) {
          _Falling.snowflake => meadowSnowLight,
          _Falling.petal => _petalColour,
          _Falling.leaf => Color.lerp(_leafGold, _leafRust, fleck.tone)!,
        };
        final Color lit = light.vignette(at).onColour(colour);
        switch (kind) {
          case _Falling.snowflake:
            batch.disc(
              centre: at,
              radius: fleck.size,
              feather: feather,
              colour: lit,
              segments: _fleckSegments,
            );
          case _Falling.petal || _Falling.leaf:
            batch.fleck(
              centre: at,
              radii: Size(fleck.size, fleck.size * 0.5),
              angle: fleck.phase + fleck.spin * now,
              feather: feather,
              colour: lit,
            );
        }
      }
    }
    batch.draw(canvas);
  }

  void paintFlyers(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    final double opacity = frame.palette.dayLife;
    for (final (MeadowFlyerPose pose, bool bee) in <(MeadowFlyerPose, bool)>[
      for (final MeadowFlyerPose pose in frame.bees) (pose, true),
      for (final MeadowFlyerPose pose in frame.butterflies) (pose, false),
    ]) {
      if (pose.opacity * opacity <= 0) {
        continue;
      }
      final double size = bee ? meadowBeeSize : meadowButterflySize;
      final Rect bounds = Rect.fromCircle(
        center: pose.position,
        radius: size * pose.scale * _creatureReach,
      );
      canvas.saveLayer(
        bounds,
        Paint()..colorFilter = light.at(pose.position).filter,
      );
      creatures.paintFlyers(
        canvas,
        bees: bee ? <MeadowFlyerPose>[pose] : const <MeadowFlyerPose>[],
        butterflies: bee ? const <MeadowFlyerPose>[] : <MeadowFlyerPose>[pose],
        opacity: opacity,
        sway: (MeadowFlyerPose pose) => _flyerSway(frame, pose),
      );
      canvas.restore();
    }
  }

  void paintFireflies(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    for (final MeadowFireflyPose firefly in frame.fireflies) {
      if (firefly.opacity <= 0) {
        continue;
      }
      final Rect bounds = Rect.fromCircle(
        center: firefly.position,
        radius: firefly.size * _creatureReach,
      );
      canvas.saveLayer(
        bounds,
        Paint()..colorFilter = light.vignette(firefly.position).filter,
      );
      creatures.paintFireflies(canvas, <MeadowFireflyPose>[firefly]);
      canvas.restore();
    }
  }

  void paintSpot(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    final Offset? at = frame.spot;
    if (at == null) {
      return;
    }
    final Color glow = light.vignette(at).onColour(_spotLight);
    canvas.drawCircle(
      at,
      meadowEngineSpotRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          at,
          _spotReach,
          <Color>[glow, glow.withValues(alpha: 0)],
          <double>[0, 0.7],
        ),
    );
  }

  void paintCaption(Canvas canvas, MeadowFrame frame) {
    final String? text = frame.caption;
    if (frame.mode == MeadowSceneMode.full || text == null || text.isEmpty) {
      return;
    }
    final Color colour = frame.palette.captionColour;
    final _Caption caption = switch (_caption) {
      final _Caption cached
          when cached.text == text && cached.colour == colour =>
        cached,
      _ => _Caption.build(text, colour),
    };
    _caption = caption;
    canvas.drawParagraph(
      caption.paragraph,
      Offset(
        _captionLeft,
        meadowWorldHeight - _captionBottom - caption.paragraph.height,
      ),
    );
  }

  void _bindLightSampler(ui.FragmentShader shader, int index) {
    shader.setImageSampler(
      index,
      masks.farPack,
      filterQuality: FilterQuality.low,
    );
  }

  void _paintGlow(
    Canvas canvas,
    MeadowLight light, {
    required Rect box,
    required Offset centre,
    required Size radii,
    required Color colour,
    required double stop,
    required double opacity,
  }) {
    if (_mistUsed == _mistShaders.length) {
      final MeadowShaderUniforms uniforms = MeadowShaderUniforms(
        _lightProgram.fragmentShader(),
      );
      _bindLightSampler(uniforms.shader, 0);
      _mistShaders.add(uniforms);
    }
    final MeadowShaderUniforms uniforms = _mistShaders[_mistUsed++];
    uniforms
      ..vec4('uGlow', centre.dx, centre.dy, radii.width, radii.height)
      ..colour('uColour', colour)
      ..vec4('uStrength', stop, opacity.clamp(0.0, 1.0), 1, 0)
      ..light(light, masks.mountainRect);
    canvas.drawRect(
      box,
      Paint()
        ..shader = uniforms.shader
        ..isAntiAlias = false,
    );
  }

  void _paintRings(
    Canvas canvas,
    MeadowFrame frame,
    MeadowFall fall,
    MeadowTint shade,
  ) {
    final _VertexBatch batch = _VertexBatch();
    final Offset centre = Offset(fall.footX, fall.base + _ringLift);
    for (final MeadowFallRing ring in fall.rings) {
      final ({double scale, double opacity}) pose = meadowRingAt(
        ring,
        frame.time,
        still: !frame.animate,
      );
      if (pose.opacity <= meadowLightFaint) {
        continue;
      }
      batch.ellipseBand(
        centre: centre,
        radii: Size(
          fall.footWidth * _ringRadiusX * pose.scale,
          fall.footWidth * _ringRadiusY * pose.scale,
        ),
        halfWidth: _ringStroke * pose.scale / 2,
        feather: 1 / frame.viewport.scale,
        colour: _fallLight(frame.palette, shade, _ringAlpha * pose.opacity),
        segments: _ringSegments,
      );
    }
    batch.draw(canvas);
  }

  void _paintSpray(
    Canvas canvas,
    MeadowFrame frame,
    MeadowFall fall,
    MeadowLight light,
  ) {
    final _VertexBatch batch = _VertexBatch();
    final bool still = !frame.animate;
    final MeadowTint shade = light.at(Offset(fall.footX, fall.base));
    for (final MeadowPuff puff in fall.puffs) {
      final ({double scale, Offset offset, double opacity}) pose = meadowPuffAt(
        puff,
        frame.time,
        still: still,
      );
      if (pose.opacity <= meadowLightFaint) {
        continue;
      }
      final double radius = puff.rx * pose.scale;
      batch.glow(
        centre: Offset(puff.x, fall.base - _puffLift) + pose.offset,
        radii: Size(radius, radius * _puffSquash),
        colour: _fallLight(frame.palette, shade, _puffAlpha * pose.opacity),
        segments: _puffSegments,
      );
    }
    for (final MeadowDroplet droplet in fall.spray) {
      final ({Offset offset, double opacity}) pose = meadowDropletAt(
        droplet,
        frame.time,
        still: still,
      );
      if (pose.opacity <= meadowLightFaint) {
        continue;
      }
      batch.disc(
        centre: Offset(droplet.x, droplet.y) + pose.offset,
        radius: droplet.radius,
        feather: 1 / frame.viewport.scale,
        colour: _fallLight(frame.palette, shade, _dropletAlpha * pose.opacity),
        segments: _dropletSegments,
      );
    }
    batch.draw(canvas);
  }

  Color _fallLight(MeadowPalette palette, MeadowTint shade, double alpha) {
    final Color lit = shade.onColour(palette.wfHi);
    return lit.withValues(alpha: palette.wfHi.a * alpha);
  }

  void _paintGrass(
    Canvas canvas,
    MeadowFrame frame,
    MeadowGrassMasks band,
    MeadowLight light,
    MeadowSeasonTurn turn,
  ) {
    final int index = _grassIndex[band] ?? 0;
    void draw(
      int piece,
      Offset Function(Offset point) place, [
      Float64List? matrix,
    ]) {
      if (turn.isPlain) {
        _drawLit(canvas, band.pieces[piece], light, 1, place);
        return;
      }
      final double order = seasonOrder(
        terrain.seed,
        meadowGrassPart + index * _grassStride + piece,
      );
      _drawLit(
        canvas,
        band.pieces[piece],
        light,
        turn.grassOpacityAt(order),
        place,
        shift: turn.grassAt(order),
        matrix: matrix,
      );
    }

    if (!band.band.animated) {
      for (int piece = 0; piece < band.pieces.length; piece++) {
        draw(piece, _identity);
      }
      return;
    }
    final double skew = math.tan(
      meadowGrassSkew(frame.now - frame.phase(band.band.delay)),
    );
    final double originY = band.base;
    Offset skewed(Offset point) =>
        Offset(point.dx + skew * (point.dy - originY), point.dy);
    final Float64List shear = Float64List.fromList(<double>[
      1, 0, 0, 0, //
      skew, 1, 0, 0, //
      0, 0, 1, 0, //
      -skew * originY, 0, 0, 1, //
    ]);
    for (int piece = 0; piece < band.pieces.length; piece++) {
      draw(piece, skewed, shear);
    }
  }

  void _paintSpruce(
    Canvas canvas,
    MeadowFrame frame,
    MeadowSpruceMask spruce,
    MeadowLight light,
    MeadowSeasonTurn turn,
  ) {
    final int day = spruce.spruce.day;
    if (frame.growthPoint <= day) {
      return;
    }
    final double opacity = _revealOpacity(frame, day);
    if (opacity <= meadowLightFaint) {
      return;
    }
    final Offset origin = spruce.swayOrigin;
    final double angle = meadowCrownAngle(frame.now);
    final double cos = math.cos(angle);
    final double sin = math.sin(angle);
    Offset turned(Offset point) {
      final Offset d = point - origin;
      return origin + Offset(cos * d.dx - sin * d.dy, sin * d.dx + cos * d.dy);
    }

    _drawLit(
      canvas,
      spruce.image,
      light,
      opacity,
      turned,
      matrix: Float64List.fromList(<double>[
        cos, sin, 0, 0, //
        -sin, cos, 0, 0, //
        0, 0, 1, 0, //
        origin.dx - cos * origin.dx + sin * origin.dy,
        origin.dy - sin * origin.dx - cos * origin.dy,
        0,
        1,
      ]),
      shift: turn.isPlain
          ? MeadowSeasonShift.identity
          : turn.foliageAt(seasonOrder(terrain.seed, meadowSprucePart)),
    );
  }

  void _paintPocket(
    Canvas canvas,
    MeadowFrame frame,
    MeadowMistPocket pocket,
    MeadowLight light,
  ) {
    final MeadowWindow? window = frame.heaviest;
    if (window == null || frame.growthPoint <= window.first) {
      return;
    }
    final MeadowPalette palette = frame.palette;
    final double target = palette.fogP * window.mistStrength;
    final double each =
        1 - math.pow(1 - target, 1 / plants.pockets.length).toDouble();
    final double opacity =
        each / palette.fog.a * _revealOpacity(frame, window.first);
    if (opacity <= meadowLightFaint) {
      return;
    }
    final Rect box = pocket.bounds.shift(
      Offset(
        meadowMistDrift(
          frame.now,
          period: pocket.period,
          phase: frame.phase(pocket.phase),
        ),
        0,
      ),
    );
    _paintGlow(
      canvas,
      light,
      box: box,
      centre: box.center,
      radii: _farthestCorner(box, box.center),
      colour: palette.fog,
      stop: _pocketStop,
      opacity: opacity,
    );
  }

  void _drawLit(
    Canvas canvas,
    MeadowMask piece,
    MeadowLight light,
    double opacity,
    Offset Function(Offset point) place, {
    MeadowSeasonShift shift = MeadowSeasonShift.identity,
    Float64List? matrix,
  }) {
    if (!shift.isIdentity) {
      _drawShifted(canvas, piece, light, opacity, place, shift, matrix);
      return;
    }
    final Rect rect = piece.rect;
    final int columns = math.max(1, (rect.width / _meshStep).ceil());
    final int rows = math.max(1, (rect.height / _meshStep).ceil());
    final int count = (columns + 1) * (rows + 1);
    final Float32List positions = Float32List(count * 2);
    final Float32List texture = Float32List(count * 2);
    final Int32List colours = Int32List(count);
    final double sx = piece.image.width / rect.width;
    final double sy = piece.image.height / rect.height;
    for (int row = 0; row <= rows; row++) {
      for (int column = 0; column <= columns; column++) {
        final int i = row * (columns + 1) + column;
        final Offset local = Offset(
          rect.left + rect.width * column / columns,
          rect.top + rect.height * row / rows,
        );
        final Offset world = place(local);
        positions
          ..[i * 2] = world.dx
          ..[i * 2 + 1] = world.dy;
        texture
          ..[i * 2] = (local.dx - rect.left) * sx
          ..[i * 2 + 1] = (local.dy - rect.top) * sy;
        colours[i] = light.at(world).atop.toARGB32();
      }
    }
    final Uint16List indices = Uint16List(columns * rows * 6);
    int next = 0;
    for (int row = 0; row < rows; row++) {
      for (int column = 0; column < columns; column++) {
        final int a = row * (columns + 1) + column;
        final int b = a + 1;
        final int c = a + columns + 1;
        final int d = c + 1;
        indices
          ..[next++] = a
          ..[next++] = b
          ..[next++] = d
          ..[next++] = a
          ..[next++] = d
          ..[next++] = c;
      }
    }
    final ui.Vertices mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      colors: colours,
      indices: indices,
    );
    try {
      canvas.drawVertices(
        mesh,
        meadowTintMode,
        Paint()
          ..shader = _imageShader(piece.image)
          ..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0)),
      );
    } finally {
      mesh.dispose();
    }
  }

  void _drawShifted(
    Canvas canvas,
    MeadowMask piece,
    MeadowLight light,
    double opacity,
    Offset Function(Offset point) place,
    MeadowSeasonShift shift,
    Float64List? matrix,
  ) {
    final Rect rect = piece.rect;
    final int columns = math.max(1, (rect.width / _meshStep).ceil());
    final int rows = math.max(1, (rect.height / _meshStep).ceil());
    final double sx = piece.image.width / rect.width;
    final double sy = piece.image.height / rect.height;
    final double cellWidth = rect.width / columns;
    final double cellHeight = rect.height / rows;
    final List<MeadowTint> tints = <MeadowTint>[
      for (int row = 0; row < rows; row++)
        for (int column = 0; column < columns; column++)
          light.at(
            place(
              Offset(
                rect.left + cellWidth * (column + 0.5),
                rect.top + cellHeight * (row + 0.5),
              ),
            ),
          ),
    ];
    final Color alpha = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0));
    Paint paintFor(MeadowTint tint) => Paint()
      ..color = alpha
      ..filterQuality = FilterQuality.low
      ..isAntiAlias = false
      ..colorFilter = meadowLitShift(shift, tint).filter;
    canvas.save();
    if (matrix != null) {
      canvas.transform(matrix);
    }
    if (tints.every((MeadowTint tint) => tint.sameAs(tints.first))) {
      canvas.drawImageRect(
        piece.image,
        Rect.fromLTWH(
          0,
          0,
          piece.image.width.toDouble(),
          piece.image.height.toDouble(),
        ),
        rect,
        paintFor(tints.first),
      );
    } else {
      for (int row = 0; row < rows; row++) {
        for (int column = 0; column < columns; column++) {
          canvas.drawImageRect(
            piece.image,
            Rect.fromLTWH(
              cellWidth * column * sx,
              cellHeight * row * sy,
              cellWidth * sx,
              cellHeight * sy,
            ),
            Rect.fromLTWH(
              rect.left + cellWidth * column,
              rect.top + cellHeight * row,
              cellWidth,
              cellHeight,
            ),
            paintFor(tints[row * columns + column]),
          );
        }
      }
    }
    canvas.restore();
  }

  ui.ImageShader _imageShader(ui.Image image) =>
      _imageShaders[image] ??= ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.low,
      );

  void _paintPlants(
    Canvas canvas,
    MeadowFrame frame,
    List<MeadowPlant> run,
    MeadowLight light,
    MeadowSeasonTurn turn,
  ) {
    final List<(MeadowPlant, MeadowPlantSprite)> shown =
        <(MeadowPlant, MeadowPlantSprite)>[
          for (final MeadowPlant plant in run)
            if (meadowPlantShown(frame, plant) != null)
              if (atlas.spriteOf(plant.dayIndex)
                  case final MeadowPlantSprite sprite)
                (plant, sprite),
        ];
    int first = 0;
    while (first < shown.length) {
      final int sheet = shown[first].$2.sheet;
      final double opacity = _plantOpacity(frame, shown[first].$1);
      int end = first + 1;
      while (end < shown.length &&
          shown[end].$2.sheet == sheet &&
          _plantOpacity(frame, shown[end].$1) == opacity) {
        end++;
      }
      _drawPlants(
        canvas,
        frame,
        shown.sublist(first, end),
        sheet,
        opacity,
        light,
      );
      first = end;
    }
    if (!turn.isPlain) {
      _paintBloomSnow(canvas, frame, shown, light, turn);
    }
  }

  void _paintBloomSnow(
    Canvas canvas,
    MeadowFrame frame,
    List<(MeadowPlant, MeadowPlantSprite)> shown,
    MeadowLight light,
    MeadowSeasonTurn turn,
  ) {
    final _VertexBatch batch = _VertexBatch();
    final double feather = 1 / frame.viewport.scale;
    for (final (MeadowPlant plant, MeadowPlantSprite sprite) in shown) {
      final double snow = turn.bloomSnowAt(
        seasonOrder(terrain.seed, meadowBloomPart + plant.dayIndex),
      );
      final double opacity = _plantOpacity(frame, plant);
      if (snow * opacity <= meadowLightFaint) {
        continue;
      }
      final double grown = _growIn(frame, plant).scale;
      final RSTransform rest = atlas.placement(sprite);
      final RSTransform swayed = atlas.placement(
        sprite,
        rotation: _swayOf(frame, plant),
        scale: grown,
      );
      for (final Offset head in plant.heads) {
        final double x = (head.dx - rest.tx) / rest.scos;
        final double y = (head.dy - rest.ty) / rest.scos;
        final Offset drawn = Offset(
          swayed.scos * x - swayed.ssin * y + swayed.tx,
          swayed.ssin * x + swayed.scos * y + swayed.ty,
        );
        final double size = plant.scale * grown;
        final Offset centre = drawn - Offset(0, _capLift * size);
        final Color colour = light
            .at(centre)
            .onColour(meadowSnowLight)
            .withValues(alpha: _capAlpha * snow * opacity);
        batch.fleck(
          centre: centre,
          radii: Size(_capWidth * size, _capHeight * size),
          angle: 0,
          feather: feather,
          colour: colour,
        );
      }
    }
    batch.draw(canvas);
  }

  double _plantOpacity(MeadowFrame frame, MeadowPlant plant) {
    final double opacity = meadowPlantShown(frame, plant)?.opacity ?? 0;
    return (opacity.clamp(0.0, 1.0) * 255).roundToDouble() / 255;
  }

  void _drawPlants(
    Canvas canvas,
    MeadowFrame frame,
    List<(MeadowPlant, MeadowPlantSprite)> sprites,
    int sheet,
    double opacity,
    MeadowLight light,
  ) {
    final ui.Image? image = atlas.imageOf(sheet);
    if (image == null || opacity <= 0) {
      return;
    }
    const int cells = _plantCells;
    const int corners = (cells + 1) * (cells + 1);
    final int count = sprites.length;
    final Float32List positions = Float32List(count * corners * 2);
    final Float32List texture = Float32List(count * corners * 2);
    final Int32List colours = Int32List(count * corners);
    final Uint16List indices = Uint16List(count * cells * cells * 6);
    int next = 0;
    for (int i = 0; i < count; i++) {
      final (MeadowPlant plant, MeadowPlantSprite sprite) = sprites[i];
      final RSTransform placement = atlas.placement(
        sprite,
        rotation: _swayOf(frame, plant),
        scale: _growIn(frame, plant).scale,
      );
      final Rect source = sprite.source;
      for (int row = 0; row <= cells; row++) {
        for (int column = 0; column <= cells; column++) {
          final int v = i * corners + row * (cells + 1) + column;
          final double x = source.width * column / cells;
          final double y = source.height * row / cells;
          final Offset world = Offset(
            placement.scos * x - placement.ssin * y + placement.tx,
            placement.ssin * x + placement.scos * y + placement.ty,
          );
          positions
            ..[v * 2] = world.dx
            ..[v * 2 + 1] = world.dy;
          texture
            ..[v * 2] = source.left + x
            ..[v * 2 + 1] = source.top + y;
          colours[v] = light.at(world).atop.toARGB32();
        }
      }
      for (int row = 0; row < cells; row++) {
        for (int column = 0; column < cells; column++) {
          final int a = i * corners + row * (cells + 1) + column;
          final int b = a + 1;
          final int c = a + cells + 1;
          final int d = c + 1;
          indices
            ..[next++] = a
            ..[next++] = b
            ..[next++] = d
            ..[next++] = a
            ..[next++] = d
            ..[next++] = c;
        }
      }
    }
    final ui.Vertices mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      colors: colours,
      indices: indices,
    );
    try {
      canvas.drawVertices(
        mesh,
        meadowTintMode,
        Paint()
          ..shader = _imageShader(image)
          ..color = Color.fromRGBO(0, 0, 0, opacity),
      );
    } finally {
      mesh.dispose();
    }
  }

  ({double scale, double opacity}) _growIn(
    MeadowFrame frame,
    MeadowPlant plant,
  ) => _grownIn(frame, plant);

  double _swayOf(MeadowFrame frame, MeadowPlant plant) =>
      meadowSwayAngle(frame.animate ? frame.time - plant.swayPhase : 0);

  MeadowFlyerSway _flyerSway(MeadowFrame frame, MeadowFlyerPose pose) {
    final MeadowFlyerSway arriving = _swayOn(
      frame,
      pose.flower,
      pose.flowerHold,
      pose.position,
    );
    final MeadowFlyerSway leaving = _swayOn(
      frame,
      pose.left,
      pose.leftHold,
      pose.position,
    );
    return (
      offset: arriving.offset + leaving.offset,
      angle: arriving.angle + leaving.angle,
    );
  }

  MeadowFlyerSway _swayOn(MeadowFrame frame, int? day, double hold, Offset at) {
    final MeadowPlant? plant = day == null ? null : order.plantsByDay[day];
    final MeadowPlantSprite? sprite = day == null ? null : atlas.spriteOf(day);
    if (hold <= 0 ||
        plant == null ||
        sprite == null ||
        plant.dayIndex >= frame.growthPoint) {
      return (offset: Offset.zero, angle: 0);
    }
    final double angle = _swayOf(frame, plant);
    final RSTransform rest = atlas.placement(sprite);
    final RSTransform swayed = atlas.placement(
      sprite,
      rotation: angle,
      scale: _growIn(frame, plant).scale,
    );
    final double x = (at.dx - rest.tx) / rest.scos;
    final double y = (at.dy - rest.ty) / rest.scos;
    final Offset moved = Offset(
      swayed.scos * x - swayed.ssin * y + swayed.tx,
      swayed.ssin * x + swayed.scos * y + swayed.ty,
    );
    return (offset: (moved - at) * hold, angle: angle * hold);
  }

  double _revealOpacity(MeadowFrame frame, int day) {
    final double? revealed = frame.reveals[day];
    if (!frame.animate || revealed == null) {
      return 1;
    }
    return meadowFade(frame.time - revealed, meadowRevealSeconds);
  }
}

Offset _identity(Offset point) => point;

({double scale, double opacity})? meadowPlantShown(
  MeadowFrame frame,
  MeadowPlant plant,
) {
  if (plant.hidden || plant.dayIndex >= frame.growthPoint) {
    return null;
  }
  final ({double scale, double opacity}) grown = _grownIn(frame, plant);
  return (
    scale: grown.scale,
    opacity: _highlightedAt(frame, plant.dayIndex) * grown.opacity,
  );
}

({double scale, double opacity}) _grownIn(
  MeadowFrame frame,
  MeadowPlant plant,
) {
  final double? revealed = frame.reveals[plant.dayIndex];
  return frame.animate && frame.growAnimated && revealed != null
      ? meadowGrowIn(frame.time - revealed)
      : (scale: 1, opacity: 1);
}

double _highlightedAt(MeadowFrame frame, int day) {
  final double target = _rangeOpacity(frame.highlight, day);
  if (!frame.animate) {
    return target;
  }
  final double progress = meadowFade(
    frame.time - frame.highlightSince,
    meadowHighlightSeconds,
  );
  if (progress >= 1) {
    return target;
  }
  final double from = _rangeOpacity(frame.previousHighlight, day);
  return from + (target - from) * progress;
}

double _rangeOpacity(MeadowRange? range, int day) =>
    range == null || (day >= range.first && day <= range.last)
    ? 1
    : meadowEngineDimmedOpacity;

Rect _ovalOf(
  MeadowEllipse ellipse, {
  Offset shift = Offset.zero,
  double scale = 1,
}) => Rect.fromCenter(
  center: ellipse.centre + shift,
  width: ellipse.radiusX * 2 * scale,
  height: ellipse.radiusY * 2 * scale,
);

Offset _pointIn(Rect box, Offset fraction) => Offset(
  box.left + box.width * fraction.dx,
  box.top + box.height * fraction.dy,
);

Size _farthestCorner(Rect box, Offset centre) => Size(
  math.max(centre.dx - box.left, box.right - centre.dx) * math.sqrt2,
  math.max(centre.dy - box.top, box.bottom - centre.dy) * math.sqrt2,
);

class _Mark {
  const _Mark({
    required this.oval,
    required this.colour,
    required this.opacity,
    this.stroke,
  });

  final Rect oval;
  final Color colour;
  final double opacity;
  final double? stroke;
}

class _Caption {
  const _Caption(this.text, this.colour, this.paragraph);

  factory _Caption.build(String text, Color colour) {
    final ui.ParagraphBuilder builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(
              fontFamily: TypographyTokens.accent,
              fontSize: _captionSize,
              fontWeight: FontWeight.w600,
              maxLines: 1,
            ),
          )
          ..pushStyle(
            ui.TextStyle(
              color: colour,
              fontFamily: TypographyTokens.accent,
              fontSize: _captionSize,
              fontWeight: FontWeight.w600,
            ),
          )
          ..addText(text);
    final ui.Paragraph paragraph = builder.build()
      ..layout(const ui.ParagraphConstraints(width: meadowWorldWidth));
    return _Caption(text, colour, paragraph);
  }

  final String text;
  final Color colour;
  final ui.Paragraph paragraph;
}

final class _VertexBatch {
  final List<Offset> _positions = <Offset>[];
  final List<Color> _colours = <Color>[];

  void _triangle(Offset a, Color ca, Offset b, Color cb, Offset c, Color cc) {
    _positions
      ..add(a)
      ..add(b)
      ..add(c);
    _colours
      ..add(ca)
      ..add(cb)
      ..add(cc);
  }

  void _band(
    List<Offset> inner,
    Color innerColour,
    List<Offset> outer,
    Color outerColour,
  ) {
    for (int i = 0; i < inner.length; i++) {
      final int next = (i + 1) % inner.length;
      _triangle(
        inner[i],
        innerColour,
        outer[i],
        outerColour,
        outer[next],
        outerColour,
      );
      _triangle(
        inner[i],
        innerColour,
        outer[next],
        outerColour,
        inner[next],
        innerColour,
      );
    }
  }

  void _fan(
    Offset centre,
    Color centreColour,
    List<Offset> rim,
    Color rimColour,
  ) {
    for (int i = 0; i < rim.length; i++) {
      _triangle(
        centre,
        centreColour,
        rim[i],
        rimColour,
        rim[(i + 1) % rim.length],
        rimColour,
      );
    }
  }

  static List<Offset> _ellipse(
    Offset centre,
    Size radii,
    int segments,
  ) => <Offset>[
    for (int i = 0; i < segments; i++)
      centre +
          Offset(
            math.max(0.0, radii.width) * math.cos(i / segments * 2 * math.pi),
            math.max(0.0, radii.height) * math.sin(i / segments * 2 * math.pi),
          ),
  ];

  static Size _grown(Size radii, double by) =>
      Size(radii.width + by, radii.height + by);

  void ellipseBand({
    required Offset centre,
    required Size radii,
    required double halfWidth,
    required double feather,
    required Color colour,
    required int segments,
  }) {
    final double plateau = math.max(0.0, halfWidth - feather / 2);
    final Color peak = colour.withValues(
      alpha: colour.a * math.min(1.0, 2 * halfWidth / feather),
    );
    final Color clear = colour.withValues(alpha: 0);
    final List<Offset> innerEdge = _ellipse(
      centre,
      _grown(radii, -plateau - feather),
      segments,
    );
    final List<Offset> inner = _ellipse(
      centre,
      _grown(radii, -plateau),
      segments,
    );
    final List<Offset> outer = _ellipse(
      centre,
      _grown(radii, plateau),
      segments,
    );
    final List<Offset> outerEdge = _ellipse(
      centre,
      _grown(radii, plateau + feather),
      segments,
    );
    _band(innerEdge, clear, inner, peak);
    _band(inner, peak, outer, peak);
    _band(outer, peak, outerEdge, clear);
  }

  void glow({
    required Offset centre,
    required Size radii,
    required Color colour,
    required int segments,
  }) {
    _fan(
      centre,
      colour,
      _ellipse(centre, radii, segments),
      colour.withValues(alpha: 0),
    );
  }

  void fleck({
    required Offset centre,
    required Size radii,
    required double angle,
    required double feather,
    required Color colour,
  }) {
    final double cos = math.cos(angle);
    final double sin = math.sin(angle);
    List<Offset> turned(Size size) => <Offset>[
      for (final Offset point in _ellipse(Offset.zero, size, _fleckSegments))
        centre +
            Offset(
              cos * point.dx - sin * point.dy,
              sin * point.dx + cos * point.dy,
            ),
    ];
    final Color clear = colour.withValues(alpha: 0);
    final List<Offset> core = turned(_grown(radii, -feather / 2));
    _fan(centre, colour, core, colour);
    _band(core, colour, turned(_grown(radii, feather / 2)), clear);
  }

  void disc({
    required Offset centre,
    required double radius,
    required double feather,
    required Color colour,
    required int segments,
  }) {
    final double plateau = math.max(0.0, radius - feather / 2);
    final double cover = radius / feather;
    final Color peak = colour.withValues(
      alpha: colour.a * math.min(1.0, 3 * cover * cover),
    );
    final List<Offset> core = _ellipse(
      centre,
      Size(plateau, plateau),
      segments,
    );
    _fan(centre, peak, core, peak);
    _band(
      core,
      peak,
      _ellipse(centre, Size(plateau + feather, plateau + feather), segments),
      colour.withValues(alpha: 0),
    );
  }

  void draw(Canvas canvas) {
    if (_positions.isEmpty) {
      return;
    }
    final ui.Vertices vertices = ui.Vertices(
      ui.VertexMode.triangles,
      _positions,
      colors: _colours,
    );
    try {
      canvas.drawVertices(vertices, BlendMode.dst, Paint());
    } finally {
      vertices.dispose();
    }
  }
}

int _fullNumber(_Falling kind) => switch (kind) {
  _Falling.snowflake => _snowflakes,
  _Falling.petal => _petals,
  _Falling.leaf => _leaves,
};
