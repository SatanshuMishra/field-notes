import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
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
const double _reflectionBelow = 80;
const double _reflectionAcross = 1.25;
const double _reflectionDown = 2.5;
const int _bytesPerPixel = 4;

double debugMeadowReflectionDetail = 1;

enum MeadowBackgroundPart { sky, land }

const Map<String, int> meadowValueSlots = <String, int>{
  'uFrame': 0,
  'uSkyTop': 1,
  'uSkyMiddle': 2,
  'uSkyHorizon': 3,
  'uWarm': 4,
  'uWarmGeometry': 5,
  'uMilky': 6,
  'uStarsRect': 7,
  'uStarGrid': 8,
  'uShooting': 9,
  'uSun': 10,
  'uSunColour': 11,
  'uMoon': 12,
  'uMoonGlow': 13,
  'uMoonShade': 14,
  'uCloudInfo': 15,
  'uCloudTop': 16,
  'uCloudBottom': 17,
  'uMountainRect': 18,
  'uFogRect': 19,
  'uFog': 20,
  'uFogOpacity': 21,
  'uFogBand': 22,
  'uFogStops': 23,
  'uFogAlphas': 24,
  'uLit': 25,
  'uShade': 26,
  'uSides': 27,
  'uHighFade': 28,
  'uMassifFade': 29,
  'uLightInfo': 30,
  'uNight': 31,
  'uNightColour': 32,
  'uRays': 33,
  'uVignette': 34,
  'uVignetteShade': 35,
  'uVignetteGap': 36,
  'uGroundRect': 37,
  'uWaterInfo': 38,
  'uLake': 39,
  'uLk1': 40,
  'uLk2': 41,
  'uSt2': 42,
  'uWDeep': 43,
  'uWSh': 44,
  'uLkHi': 45,
  'uSeason': 46,
  'uSnow': 47,
  'uSnowLine': 48,
  'uSnowLight': 49,
  'uSnowShade': 50,
  'uForest': 51,
  'uIceCrack': 52,
  'uReflectionRect': 53,
};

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

  void rectElement(String name, int index, Rect rect) =>
      element(name, index, rect.left, rect.top, rect.width, rect.height);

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

class MeadowPackedUniforms extends MeadowShaderUniforms {
  MeadowPackedUniforms(super.shader);

  late final UniformArray<UniformVec4Slot> _values = shader.getUniformVec4Array(
    'uValues',
  );

  @override
  void vec4(String name, double x, double y, double z, double w) {
    _values[meadowValueSlots[name]!].set(x, y, z, w);
  }
}

void meadowBindSamplers(FragmentShader shader, List<Image> samplers) {
  for (int i = 0; i < samplers.length; i++) {
    shader.setImageSampler(i, samplers[i], filterQuality: FilterQuality.low);
  }
}

class MeadowBackground {
  MeadowBackground({
    required MeadowProgram sky,
    required MeadowProgram land,
    required MeadowProgram reflection,
    required this.terrain,
  }) : _sky = MeadowPackedUniforms(sky.zeroedShader()),
       _land = MeadowPackedUniforms(land.zeroedShader()),
       _ridges = MeadowPackedUniforms(reflection.zeroedShader());

  final MeadowTerrain terrain;
  final MeadowShaderUniforms _sky;
  final MeadowShaderUniforms _land;
  final MeadowShaderUniforms _ridges;
  MeadowMasks? _bound;
  Image? _reflection;
  MeadowPalette? _reflected;
  int _reflectionsMade = 0;

  int get reflectionsMade => _reflectionsMade;

  int get heldBytes {
    final Image? reflection = _reflection;
    return reflection == null
        ? 0
        : reflection.width * reflection.height * _bytesPerPixel;
  }

  void dispose() {
    _sky.shader.dispose();
    _land.shader.dispose();
    _ridges.shader.dispose();
    _reflection?.dispose();
    _reflection = null;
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
    uniforms.vec4('uFrame', pixel, 0, 0, 0);
    _mountainPalette(uniforms, masks, frame.palette);
    switch (part) {
      case MeadowBackgroundPart.sky:
        _skyPalette(uniforms, masks, frame);
      case MeadowBackgroundPart.land:
        _lakePalette(uniforms, frame.palette);
        _reflect(masks, frame.palette);
    }
    _season(uniforms, part, frame.season, meadowNightfall(frame.palette));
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
    _bindSky(masks);
    _bindLand(masks);
  }

  void _bindSky(MeadowMasks masks) {
    meadowBindSamplers(_sky.shader, <Image>[
      masks.stars.image,
      masks.clouds,
      masks.mountainBase,
      masks.nearPack,
      masks.farPack,
      masks.fogPack,
      masks.ridgeLine,
    ]);
    _sky
      ..rect('uStarsRect', masks.stars.rect)
      ..vec4(
        'uStarGrid',
        masks.stars.columns.toDouble(),
        masks.stars.rows.toDouble(),
        masks.stars.layers.toDouble(),
        masks.stars.cell,
      )
      ..rect('uFogRect', masks.fogRect);
    final List<MeadowAtlasSlot> clouds = masks.cloudSlots;
    for (int i = 0; i < clouds.length; i++) {
      final MeadowCloud cloud = terrain.sky.clouds[i];
      _sky
        ..rectElement('uCloudSource', i, clouds[i].source)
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

  void _bindLand(MeadowMasks masks) {
    _reflected = null;
    meadowBindSamplers(_ridges.shader, <Image>[
      masks.mountainBase,
      masks.nearPack,
      masks.farPack,
      masks.fogPack,
    ]);
    _ridges.rect('uFogRect', masks.fogRect);
    <int, Image>{
      0: masks.farPack,
      2: masks.ground.image,
      3: masks.waterTops,
      4: masks.waterPacks,
    }.forEach(_bindLandSampler);
    final List<MeadowAtlasSlot> tiles = masks.waterSlots;
    _land
      ..rect('uGroundRect', masks.ground.rect)
      ..rect('uReflectionRect', _reflectionRect(masks))
      ..vec4(
        'uWaterInfo',
        tiles.length.toDouble(),
        masks.waterTops.width.toDouble(),
        masks.waterTops.height.toDouble(),
        0,
      );
    for (int i = 0; i < tiles.length; i++) {
      _land
        ..rectElement('uWaterRect', i, tiles[i].rect)
        ..rectElement('uWaterSource', i, tiles[i].source);
    }
  }

  void _bindLandSampler(int index, Image image) => _land.shader.setImageSampler(
    index,
    image,
    filterQuality: FilterQuality.low,
  );

  Rect _reflectionRect(MeadowMasks masks) {
    final double bottom = masks.lakeNearY + _reflectionBelow;
    final Iterable<Rect> lake = masks.waterSlots
        .map((MeadowAtlasSlot slot) => slot.rect)
        .where((Rect rect) => rect.top < bottom);
    return Rect.fromLTRB(
      lake.map((Rect rect) => rect.left).reduce(math.min),
      masks.lakeFarY,
      lake.map((Rect rect) => rect.right).reduce(math.max),
      bottom,
    );
  }

  void _reflect(MeadowMasks masks, MeadowPalette palette) {
    if (_reflection != null && _reflected == palette) {
      return;
    }
    final Rect strip = _reflectionRect(masks);
    _mountainPalette(_ridges, masks, palette);
    _ridges
      ..rect('uMountainRect', masks.mountainRect)
      ..vec4('uLake', masks.lakeFarY, masks.lakeNearY, 0, 0);
    double detail = 1;
    assert(() {
      detail = debugMeadowReflectionDetail;
      return true;
    }());
    final int width = (strip.width * _reflectionAcross * detail).ceil();
    final int height = (strip.height * _reflectionDown * detail).ceil();
    final PictureRecorder recorder = PictureRecorder();
    Canvas(recorder)
      ..scale(width / strip.width, height / strip.height)
      ..translate(-strip.left, -strip.top)
      ..drawRect(
        strip,
        Paint()
          ..shader = _ridges.shader
          ..blendMode = BlendMode.src
          ..isAntiAlias = false,
      );
    final Picture picture = recorder.endRecording();
    final Image drawn = picture.toImageSync(width, height);
    _reflectionsMade++;
    picture.dispose();
    _bindLandSampler(1, drawn);
    _reflection?.dispose();
    _reflection = drawn;
    _reflected = palette;
  }

  void _season(
    MeadowShaderUniforms uniforms,
    MeadowBackgroundPart part,
    SeasonMoment moment,
    double nightfall,
  ) {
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
      moment.isSettled ? 0 : 1,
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
    shift('uRockFrom', from.rock);
    shift('uRockTo', to.rock);
    table('uTurnGround', SeasonChannel.ground);
    table('uTurnSnow', SeasonChannel.snow);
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
      ..vec4('uForest', from.forestGold, to.forestGold, nightfall, 0);
    if (part == MeadowBackgroundPart.land) {
      shift('uGroundFrom', from.ground);
      shift('uGroundTo', to.ground);
      shift('uLakeFrom', from.lake);
      shift('uLakeTo', to.lake);
      table('uTurnIce', SeasonChannel.ice);
      uniforms.colour('uIceCrack', meadowIceCrack);
    }
  }

  void _skyPalette(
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
      uniforms.rectElement('uCloudRect', i, rect);
    }
  }

  void _mountainPalette(
    MeadowShaderUniforms uniforms,
    MeadowMasks masks,
    MeadowPalette palette,
  ) {
    final List<MeadowFogBand> bands = terrain.mountains.fogBands;
    final MeadowFacets high = terrain.mountains.highFacets;
    final MeadowFacets massif = terrain.mountains.massifFacets;
    double fogOpacity(int band) =>
        palette.fog.a * palette.fogV * bands[band].strength;
    uniforms
      ..colour('uSkyHorizon', palette.skyHorizon)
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
  }

  void _lakePalette(MeadowShaderUniforms uniforms, MeadowPalette palette) {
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
