import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/design/tokens/typography.dart';
import 'package:field_notes/features/garden/engine/meadow_atlas.dart';
import 'package:field_notes/features/garden/engine/meadow_background.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_lit_piece.dart';
import 'package:field_notes/features/garden/engine/meadow_lit_plant.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/engine/meadow_item_lights.dart';
import 'package:field_notes/features/garden/engine/meadow_snow_rim.dart';
import 'package:field_notes/features/garden/engine/meadow_vertex_batch.dart';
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
const double _ringReach = 2;
const double _markEdge = 1;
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
const double _flyerReach = 1.5;
const Color _spotLight = Color.fromRGBO(255, 246, 220, 0.45);
const int _grassStride = 50;
const int _snowflakes = 150;
const int _petals = 36;
const int _leaves = 40;
const int _kindStride = 1000;
const double _fallingLoop = meadowWorldHeight + 24;
const double _fallingTop = 12;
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
    required this.rims,
    required this.creatures,
    required this.order,
    required MeadowProgram falls,
    required MeadowProgram light,
  }) : _fallsProgram = falls,
       _lightProgram = light;

  final MeadowTerrain terrain;
  final MeadowPlants plants;
  final MeadowMasks masks;
  final MeadowPlantAtlas atlas;
  final MeadowPlantRims rims;
  final MeadowCreatureArt creatures;
  final MeadowItemOrder order;
  final MeadowProgram _fallsProgram;
  final MeadowProgram _lightProgram;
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
  final MeadowVertexBatch _batch = MeadowVertexBatch();
  final MeadowPlantMesh _plantMesh = MeadowPlantMesh();
  final Map<int, MeadowLitPlant> _plantLooks = <int, MeadowLitPlant>{};
  final Map<MeadowMask, MeadowLitPiece> _litPieces =
      Map<MeadowMask, MeadowLitPiece>.identity();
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
    for (final MeadowLitPiece piece in _litPieces.values) {
      piece.dispose();
    }
    _litPieces.clear();
  }

  void beginFrame(Rect visible) {
    _mistUsed = 0;
    _visible = visible;
  }

  Rect _visible = Rect.zero;

  Rect _feetOf(MeadowFallMasks fall) => Rect.fromCenter(
    center: Offset(fall.fall.footX, fall.fall.base + _ringLift),
    width: fall.fall.footWidth * _ringRadiusX * 2 * _ringReach,
    height: fall.fall.footWidth * _ringRadiusY * 2 * _ringReach,
  ).expandToInclude(fall.pool.rect).expandToInclude(fall.body.rect);

  late final Rect fallFeet = masks.falls
      .map(_feetOf)
      .fold(
        Rect.zero,
        (Rect all, Rect foot) => all.isEmpty ? foot : all.expandToInclude(foot),
      );

  void paintFalls(
    Canvas canvas,
    MeadowFrame frame,
    MeadowLight light,
    double pixel,
  ) {
    final MeadowPalette palette = frame.palette;
    final List<MeadowFallMasks> falls = masks.falls;
    while (_fallShaders.length < falls.length) {
      _fallShaders.add(MeadowPackedUniforms(_fallsProgram.zeroedShader()));
    }
    for (int i = 0; i < falls.length; i++) {
      final MeadowFallMasks fall = falls[i];
      if (!_feetOf(fall).overlaps(_visible)) {
        continue;
      }
      final MeadowShaderUniforms body = _fallShaders[i];
      meadowBindSamplers(body.shader, <ui.Image>[
        masks.farPack,
        fall.body.image,
      ]);
      body
        ..vec4('uFrame', pixel, 0, 0, 0)
        ..rect('uGroundRect', fall.body.rect)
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
      if (!mark.oval.inflate((stroke ?? 0) + _markEdge).overlaps(_visible)) {
        continue;
      }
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

  void paintItems(
    Canvas canvas,
    MeadowFrame frame,
    MeadowLight light,
    MeadowItemLights lights,
  ) {
    for (final MeadowItem item in order.itemsFor(frame.heaviest)) {
      switch (item) {
        case MeadowGrassItem(:final MeadowGrassMasks band):
          _paintGrass(canvas, frame, band, lights);
        case MeadowSlabItem(:final MeadowSlabMasks slab):
          final int index = _slabIndex[slab] ?? 0;
          for (int i = 0; i < slab.pieces.length; i++) {
            final MeadowLitPiece piece = _lit(
              slab.pieces[i],
              meadowSlabPart + index * meadowSlabStride + i,
              rim: slab.rims[i],
            );
            final MeadowItemLight lit = lights.of(index + i);
            final MeadowSeasonTurn turn = lit.turn;
            piece.draw(
              canvas,
              lit.light,
              shaderOf: _imageShader,
              visible: _visible,
              shift: turn.isPlain
                  ? MeadowSeasonShift.identity
                  : turn.foliageAt(piece.order),
              snow: turn.isPlain
                  ? 0
                  : slab.snowDepth * turn.restingSnowAt(piece.order),
            );
          }
        case MeadowPlantRun(:final List<MeadowPlant> run):
          _paintPlants(canvas, frame, run, lights);
        case MeadowPocketItem(:final MeadowMistPocket pocket):
          _paintPocket(canvas, frame, pocket, light);
        case MeadowSpruceItem(:final MeadowSpruceMask spruce):
          _paintSpruce(canvas, frame, spruce, lights);
      }
    }
  }

  void paintFalling(Canvas canvas, MeadowFrame frame, MeadowLight light) {
    if (meadowSeasonIsPlain(frame.season)) {
      return;
    }
    final SeasonLife life = seasonLife(frame.season, night: light.night);
    final MeadowVertexBatch batch = _batch..start(canvas);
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
              segments: meadowFleckSegments,
            );
          case _Falling.petal || _Falling.leaf:
            batch.fleck(
              centre: at,
              radii: Size(fleck.size, fleck.size * 0.5),
              angle: fleck.phase + fleck.spin * now,
              feather: feather,
              argb: lit.toARGB32(),
              segments: meadowFleckSegments,
            );
        }
      }
    }
    batch.finish();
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
        radius: size * pose.scale * _flyerReach,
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
      canvas.saveLayer(
        creatures.fireflyBounds(firefly),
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
    if (!box.overlaps(_visible)) {
      return;
    }
    if (_mistUsed == _mistShaders.length) {
      final MeadowShaderUniforms uniforms = MeadowShaderUniforms(
        _lightProgram.zeroedShader(),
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
    final MeadowVertexBatch batch = _batch..start(canvas);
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
    batch.finish();
  }

  void _paintSpray(
    Canvas canvas,
    MeadowFrame frame,
    MeadowFall fall,
    MeadowLight light,
  ) {
    final MeadowVertexBatch batch = _batch..start(canvas);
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
    batch.finish();
  }

  Color _fallLight(MeadowPalette palette, MeadowTint shade, double alpha) {
    final Color lit = shade.onColour(palette.wfHi);
    return lit.withValues(alpha: palette.wfHi.a * alpha);
  }

  void _paintGrass(
    Canvas canvas,
    MeadowFrame frame,
    MeadowGrassMasks band,
    MeadowItemLights lights,
  ) {
    final int index = _grassIndex[band] ?? 0;
    final Float64List? shear = band.band.animated
        ? _shearOf(frame, band)
        : null;
    for (int i = 0; i < band.pieces.length; i++) {
      final MeadowLitPiece piece = _lit(
        band.pieces[i],
        meadowGrassPart + index * _grassStride + i,
      );
      final MeadowItemLight lit = lights.of(index + i);
      final MeadowSeasonTurn turn = lit.turn;
      piece.draw(
        canvas,
        lit.light,
        shaderOf: _imageShader,
        visible: _visible,
        opacity: turn.isPlain ? 1 : turn.grassOpacityAt(piece.order),
        shift: turn.isPlain
            ? MeadowSeasonShift.identity
            : turn.grassAt(piece.order),
        matrix: shear,
      );
    }
  }

  Float64List _shearOf(MeadowFrame frame, MeadowGrassMasks band) {
    final double skew = math.tan(
      meadowGrassSkew(frame.now - frame.phase(band.band.delay)),
    );
    return Float64List.fromList(<double>[
      1, 0, 0, 0, //
      skew, 1, 0, 0, //
      0, 0, 1, 0, //
      -skew * band.base, 0, 0, 1, //
    ]);
  }

  MeadowLitPiece _lit(
    MeadowMask mask,
    int part, {
    bool turns = false,
    MeadowSnowRim? rim,
  }) => _litPieces[mask] ??= MeadowLitPiece(
    mask,
    order: seasonOrder(terrain.seed, part),
    turns: turns,
    rim: rim,
  );

  void _paintSpruce(
    Canvas canvas,
    MeadowFrame frame,
    MeadowSpruceMask spruce,
    MeadowItemLights lights,
  ) {
    final MeadowItemLight lit = lights.of(meadowSprucePart);
    final MeadowSeasonTurn turn = lit.turn;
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
    final MeadowLitPiece piece = _lit(
      spruce.image,
      meadowSprucePart,
      turns: true,
      rim: spruce.rim,
    );
    piece.draw(
      canvas,
      lit.light,
      shaderOf: _imageShader,
      visible: _visible,
      opacity: opacity,
      snow: turn.isPlain
          ? 0
          : spruce.snowDepth * turn.restingSnowAt(piece.order),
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
          : turn.foliageAt(piece.order),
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
    MeadowItemLights lights,
  ) {
    final List<MeadowPlantPose> shown = <MeadowPlantPose>[
      for (final MeadowPlant plant in run) ?_poseOf(frame, plant, lights),
    ];
    int first = 0;
    while (first < shown.length) {
      final int sheet = shown[first].look.sprite.sheet;
      final double opacity = shown[first].opacity;
      int end = first + 1;
      while (end < shown.length &&
          shown[end].look.sprite.sheet == sheet &&
          shown[end].opacity == opacity) {
        end++;
      }
      final ui.Image? image = atlas.imageOf(sheet);
      if (image != null && opacity > 0) {
        _plantMesh.draw(
          canvas,
          shown,
          first: first,
          end: end,
          paint: Paint()
            ..shader = _imageShader(image)
            ..color = Color.fromRGBO(0, 0, 0, opacity),
        );
      }
      first = end;
    }
  }

  MeadowPlantPose? _poseOf(
    MeadowFrame frame,
    MeadowPlant plant,
    MeadowItemLights lights,
  ) {
    final ({double scale, double opacity})? grown = meadowPlantShown(
      frame,
      plant,
    );
    final MeadowPlantSprite? sprite = atlas.spriteOf(plant.dayIndex);
    if (grown == null || sprite == null) {
      return null;
    }
    final MeadowLitPlant look = _plantLooks[plant.dayIndex] ??= MeadowLitPlant(
      plant,
      sprite,
      rest: atlas.placement(sprite),
      rim: rims[plant.dayIndex],
      order: seasonOrder(terrain.seed, meadowBloomPart + plant.dayIndex),
    );
    if (!look.isIn(_visible)) {
      return null;
    }
    final MeadowItemLight lit = lights.of(plant.dayIndex);
    return MeadowPlantPose(
      look: look,
      light: lit.light,
      placement: atlas.placement(
        sprite,
        rotation: _swayOf(frame, plant),
        scale: grown.scale,
      ),
      grown: grown.scale,
      opacity: (grown.opacity.clamp(0.0, 1.0) * 255).roundToDouble() / 255,
      snow: lit.turn.isPlain
          ? 0
          : meadowBloomSnowDepth *
                plant.scale *
                grown.scale *
                lit.turn.restingSnowAt(look.order),
    );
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

int _fullNumber(_Falling kind) => switch (kind) {
  _Falling.snowflake => _snowflakes,
  _Falling.petal => _petals,
  _Falling.leaf => _leaves,
};
