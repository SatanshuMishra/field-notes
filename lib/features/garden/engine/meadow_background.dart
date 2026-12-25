import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/render/meadow_motion.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/season/season.dart';

const int meadowBackgroundClouds = 8;
const int meadowBackgroundTiles = 8;

const double _degrees = math.pi / 180;
const double _moonRadius = 17;
const double _moonShadeLift = 0.68;
const Offset _shootingLength = Offset(45, 1);
const double _edge = 2;
const int _seedSpread = 997;
const double _seedScale = 61;

enum MeadowBackgroundPart { sky, land }

class MeadowShaderUniforms {
  MeadowShaderUniforms(this.shader);

  final FragmentShader shader;
  final Map<String, UniformVec4Slot> _slots = <String, UniformVec4Slot>{};
  final Map<String, UniformArray<UniformVec4Slot>> _arrays =
      <String, UniformArray<UniformVec4Slot>>{};

  void vec4(String name, double x, double y, double z, double w) {
    (_slots[name] ??= shader.getUniformVec4(name)).set(x, y, z, w);
  }

  void colour(String name, Color colour) =>
      vec4(name, colour.r, colour.g, colour.b, colour.a);

  void rect(String name, Rect rect) =>
      vec4(name, rect.left, rect.top, rect.width, rect.height);

  void element(String name, int index, double x, double y, double z, double w) {
    (_arrays[name] ??= shader.getUniformVec4Array(name))[index].set(x, y, z, w);
  }

  void light(MeadowLight light, Rect landRect, {Rect gap = Rect.zero}) {
    rect('uMountainRect', landRect);
    rect('uVignetteGap', gap);
    vec4(
      'uLightInfo',
      light.nightCentreAlpha,
      light.nightAlpha,
      light.night ? 1 : 0,
      meadowLightVignetteClearStop,
    );
    vec4(
      'uNight',
      light.nightCentre.dx,
      light.nightCentre.dy,
      meadowOverlayRadii.width,
      meadowOverlayRadii.height,
    );
    colour('uNightColour', light.nightColour);
    vec4('uRays', light.sun.dx, light.sun.dy, light.rays, light.raysGlowAlpha);
    colour('uSunColour', light.sunColour);
    vec4(
      'uVignette',
      meadowLightVignetteCentre.dx,
      meadowLightVignetteCentre.dy,
      meadowLightVignetteRadii.width,
      meadowLightVignetteRadii.height,
    );
    colour('uVignetteShade', meadowLightVignetteShade);
  }
}

void meadowBindMasks(FragmentShader shader, MeadowMasks masks) {
  final List<Image> samplers = <Image>[
    masks.stars.image,
    masks.clouds,
    masks.mountainBase,
    masks.nearPack,
    masks.farPack,
    masks.fogPack,
    masks.ground.image,
    masks.waterTops,
    masks.waterPacks,
  ];
  for (int i = 0; i < samplers.length; i++) {
    shader.setImageSampler(i, samplers[i], filterQuality: FilterQuality.low);
  }
}

class MeadowBackground {
  MeadowBackground({required FragmentProgram program, required this.terrain})
    : _sky = MeadowShaderUniforms(program.fragmentShader()),
      _land = MeadowShaderUniforms(program.fragmentShader());

  final MeadowTerrain terrain;
  final MeadowShaderUniforms _sky;
  final MeadowShaderUniforms _land;
  MeadowMasks? _bound;

  void dispose() {
    _sky.shader.dispose();
    _land.shader.dispose();
  }

  Rect skyRect(MeadowMasks masks) => Rect.fromLTRB(
    0,
    0,
    meadowWorldWidth,
    math.min(
      meadowWorldHeight,
      math.max(masks.mountainRect.bottom, masks.groundTop + _edge),
    ),
  );

  Rect landRect(MeadowMasks masks) => Rect.fromLTRB(
    0,
    math.min(masks.ground.rect.top, masks.waterRect.top),
    meadowWorldWidth,
    meadowWorldHeight,
  );

  void paint(
    Canvas canvas, {
    required MeadowBackgroundPart part,
    required MeadowMasks masks,
    required MeadowFrame frame,
    required MeadowLight light,
    required double pixel,
    required Rect visible,
  }) {
    if (!identical(_bound, masks)) {
      _bind(masks);
    }
    final MeadowShaderUniforms uniforms = switch (part) {
      MeadowBackgroundPart.sky => _sky,
      MeadowBackgroundPart.land => _land,
    };
    final Rect area = switch (part) {
      MeadowBackgroundPart.sky => skyRect(masks),
      MeadowBackgroundPart.land => landRect(masks),
    }.intersect(visible);
    if (area.isEmpty) {
      return;
    }
    uniforms.vec4(
      'uFrame',
      pixel,
      part == MeadowBackgroundPart.sky ? 0 : 1,
      0,
      0,
    );
    _palette(uniforms, masks, frame);
    _season(uniforms, frame.season);
    uniforms.light(
      light,
      masks.mountainRect,
      gap: meadowLightVignetteGap(visible),
    );
    canvas.drawRect(
      area,
      Paint()
        ..shader = uniforms.shader
        ..isAntiAlias = false,
    );
  }

  void _bind(MeadowMasks masks) {
    _bound = masks;
    for (final MeadowShaderUniforms uniforms in <MeadowShaderUniforms>[
      _sky,
      _land,
    ]) {
      meadowBindMasks(uniforms.shader, masks);
      uniforms
        ..rect('uStarsRect', masks.stars.rect)
        ..vec4(
          'uStarGrid',
          masks.stars.columns.toDouble(),
          masks.stars.rows.toDouble(),
          masks.stars.layers.toDouble(),
          masks.stars.cell,
        )
        ..rect('uFogRect', masks.fogRect)
        ..rect('uGroundRect', masks.ground.rect);
      final List<MeadowAtlasSlot> tiles = masks.waterSlots;
      uniforms.vec4(
        'uWaterInfo',
        tiles.length.toDouble(),
        masks.waterTops.width.toDouble(),
        masks.waterTops.height.toDouble(),
        0,
      );
      for (int i = 0; i < tiles.length; i++) {
        uniforms
          ..element(
            'uWaterRect',
            i,
            tiles[i].rect.left,
            tiles[i].rect.top,
            tiles[i].rect.width,
            tiles[i].rect.height,
          )
          ..element(
            'uWaterSource',
            i,
            tiles[i].source.left,
            tiles[i].source.top,
            tiles[i].source.width,
            tiles[i].source.height,
          );
      }
      final List<MeadowAtlasSlot> clouds = masks.cloudSlots;
      for (int i = 0; i < clouds.length; i++) {
        final MeadowCloud cloud = terrain.sky.clouds[i];
        uniforms
          ..element(
            'uCloudSource',
            i,
            clouds[i].source.left,
            clouds[i].source.top,
            clouds[i].source.width,
            clouds[i].source.height,
          )
          ..element(
            'uCloudFade',
            i,
            cloud.gradientTop,
            cloud.gradientBottom,
            0,
            0,
          );
      }
    }
  }

  void _season(MeadowShaderUniforms uniforms, SeasonMoment moment) {
    final MeadowSeasonTurn turn = MeadowSeasonTurn(moment);
    if (turn.isPlain) {
      uniforms.vec4('uSeason', 0, 0, 0, 0);
      return;
    }
    final int seed = terrain.seed;
    uniforms.vec4(
      'uSeason',
      1,
      (seed % _seedSpread) / _seedScale,
      ((seed ~/ _seedSpread) % _seedSpread) / _seedScale,
      0,
    );
    void shift(String name, MeadowSeasonShift shift) {
      for (int row = 0; row < 3; row++) {
        uniforms.element(
          name,
          row,
          shift.rows[row * 4],
          shift.rows[row * 4 + 1],
          shift.rows[row * 4 + 2],
          shift.rows[row * 4 + 3],
        );
      }
    }

    void table(String name, SeasonChannel channel) {
      final List<double> values = turn.table(channel);
      for (int slot = 0; slot < meadowSeasonTableSlots; slot++) {
        double at(int i) {
          final int index = slot * 4 + i;
          return index < values.length ? values[index] : values.last;
        }

        uniforms.element(name, slot, at(0), at(1), at(2), at(3));
      }
    }

    final MeadowSeasonLook from = turn.from;
    final MeadowSeasonLook to = turn.to;
    shift('uGroundFrom', from.ground);
    shift('uGroundTo', to.ground);
    shift('uRockFrom', from.rock);
    shift('uRockTo', to.rock);
    shift('uLakeFrom', from.lake);
    shift('uLakeTo', to.lake);
    table('uTurnGround', SeasonChannel.ground);
    table('uTurnSnow', SeasonChannel.snow);
    table('uTurnIce', SeasonChannel.ice);
    uniforms
      ..vec4(
        'uSnow',
        from.groundSnow,
        to.groundSnow,
        from.rockSnow,
        to.rockSnow,
      )
      ..vec4('uSnowLine', from.rockSnowLine, to.rockSnowLine, from.ice, to.ice)
      ..colour('uSnowLight', meadowSnowLight)
      ..colour('uSnowShade', meadowSnowShade)
      ..colour('uIce', meadowIce)
      ..colour('uIceCrack', meadowIceCrack);
  }

  void _palette(
    MeadowShaderUniforms uniforms,
    MeadowMasks masks,
    MeadowFrame frame,
  ) {
    final MeadowPalette palette = frame.palette;
    final double now = frame.now;
    final MeadowSkyDressing sky = terrain.sky;
    uniforms
      ..colour('uSkyTop', palette.skyTop)
      ..colour('uSkyMiddle', palette.skyMiddle)
      ..colour('uSkyHorizon', palette.skyHorizon)
      ..colour('uWarm', palette.warmGlowColour)
      ..vec4(
        'uWarmGeometry',
        palette.warmGlowCentre.dx,
        palette.warmGlowCentre.dy,
        meadowWarmGlowRadii.width,
        meadowWarmGlowRadii.height,
      );
    final double stars = palette.starsOpacity > meadowLightFaint
        ? palette.starsOpacity
        : 0;
    uniforms.vec4(
      'uMilky',
      sky.milkyWayAngle * _degrees,
      palette.milkyOpacity > meadowLightFaint ? palette.milkyOpacity : 0,
      stars,
      0,
    );
    final ({double shift, double opacity}) shooting = meadowShootingStar(
      frame.animate ? frame.time : -meadowShootingDelay,
    );
    final double trail = shooting.opacity * stars;
    final Offset at = sky.shootingStar + _shootingLength;
    uniforms
      ..vec4(
        'uShooting',
        at.dx,
        at.dy,
        shooting.shift,
        trail > meadowLightFaint ? trail : 0,
      )
      ..vec4('uSun', palette.sunPosition.dx, palette.sunPosition.dy, 0, 0)
      ..colour('uSunColour', palette.sunColour)
      ..vec4(
        'uMoon',
        palette.moonPosition.dx,
        palette.moonPosition.dy,
        palette.moonOpacity.clamp(0.0, 1.0),
        palette.moonShadeOffset * _moonRadius * 2 + _moonShadeLift,
      )
      ..colour('uMoonGlow', palette.moonGlowColour)
      ..colour('uMoonShade', palette.moonShadeColour)
      ..colour('uCloudTop', palette.cloudTop)
      ..colour('uCloudBottom', palette.cloudBottom);
    final List<MeadowAtlasSlot> clouds = masks.cloudSlots;
    uniforms.vec4(
      'uCloudInfo',
      clouds.length.toDouble(),
      masks.clouds.width.toDouble(),
      masks.clouds.height.toDouble(),
      0,
    );
    for (int i = 0; i < clouds.length; i++) {
      final MeadowCloud cloud = sky.clouds[i];
      final double drift = meadowCloudDrift(
        now,
        period: cloud.period,
        phase: frame.phase(cloud.phase),
      );
      final Rect rect = clouds[i].rect.shift(Offset(drift, 0));
      uniforms.element(
        'uCloudRect',
        i,
        rect.left,
        rect.top,
        rect.width,
        rect.height,
      );
    }
    final List<MeadowFogBand> bands = terrain.mountains.fogBands;
    final MeadowFacets high = terrain.mountains.highFacets;
    final MeadowFacets massif = terrain.mountains.massifFacets;
    double fogOpacity(int band) =>
        palette.fog.a * palette.fogV * bands[band].strength;
    uniforms
      ..rect('uMountainRect', masks.mountainRect)
      ..colour('uFog', palette.fog)
      ..vec4(
        'uFogOpacity',
        math.max(0, fogOpacity(0)),
        math.max(0, fogOpacity(1)),
        palette.fogV * bands[2].strength,
        0,
      )
      ..vec4(
        'uFogBand',
        bands[2].rect.top,
        bands[2].rect.bottom,
        math.max(bands[2].rect.left, masks.mountainRect.left),
        math.min(bands[2].rect.right, masks.mountainRect.right),
      )
      ..vec4(
        'uFogStops',
        MeadowFogBand.stops[0],
        MeadowFogBand.stops[1],
        MeadowFogBand.stops[2],
        0,
      )
      ..vec4(
        'uFogAlphas',
        MeadowFogBand.opacities[0],
        MeadowFogBand.opacities[1],
        MeadowFogBand.opacities[2],
        0,
      )
      ..colour('uLit', palette.lit)
      ..colour('uShade', palette.shade)
      ..vec4('uSides', palette.litL, palette.litR, palette.shL, palette.shR)
      ..vec4(
        'uHighFade',
        high.litTop,
        high.litBottom,
        high.shadeTop,
        high.shadeBottom,
      )
      ..vec4(
        'uMassifFade',
        massif.litTop,
        massif.litBottom,
        massif.shadeTop,
        massif.shadeBottom,
      );
    final MeadowWater water = terrain.water;
    final double far = water.lakeFarY;
    final double near = water.lakeNearY;
    final double stop =
        ((near - far) / (meadowWaterFloor - far) * meadowWaterStopShare * 1000)
            .roundToDouble() /
        1000;
    uniforms
      ..vec4('uLake', far, near, stop, 0)
      ..colour('uLk1', palette.lk1)
      ..colour('uLk2', palette.lk2)
      ..colour('uSt2', palette.st2)
      ..colour('uWDeep', palette.wDeep)
      ..colour('uWSh', palette.wSh)
      ..colour('uLkHi', palette.lkHi);
  }
}
