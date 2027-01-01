import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_ink.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/engine/meadow_snow_rim.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_pacer.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';

const int meadowMaskBytesPerPixel = 4;
const int meadowHorizonChannel = 0;
const int meadowHighLeftChannel = 1;
const int meadowHighRightChannel = 2;
const int meadowMassifLeftChannel = 0;
const int meadowMassifRightChannel = 1;
const int meadowLandChannel = 2;
const int meadowDeepChannel = 0;
const int meadowShallowChannel = 1;
const int meadowRippleChannel = 2;
const int meadowSheetChannel = 0;
const int meadowGlossChannel = 1;
const double meadowReflectionBlurX = 1.8;
const double meadowReflectionBlurY = 0.8;
const double meadowReflectionOpacity = 0.72;
const double meadowReflectionLift = 3;
const double meadowReflectionFade = 80;
const double meadowFresnelReach = 70;
const double meadowWaterStopShare = 0.7;
const double meadowDeepOpacity = 0.32;
const double meadowShallowOpacity = 0.42;
const double meadowWaterFloor = 640;
const int meadowAtlasPad = 4;
const double meadowStarCellLeast = 4;
const double meadowStarRadiusMost = 2;
const double meadowStarCoverReach = 0.75;

const double _edge = 2;
const int _ridgeColumns = 1440;
const int _ridgeLevels = 65535;
const Color _greenTree = Color(0x80FFFFFF);
const Color _goldenTree = Color(0xFFFFFFFF);
const double _shoreFoot = 320;
const double _shoreGolden = 0.5;
const double _slopeGolden = 0.1;
const double _grassGap = 40;
const double _streamRows = 48;
const double _treeGap = 16;
const double _treeReach = 0.3;
const double _slabRows = 12;
const double _slabSpill = 2;
const double _slabKeyLift = 2.5;
const double _mountainFloor = 350;
const double _groundGradientTop = 300;
const double _bankBlur = 1.2;
const double _blurReach = 4;
const int _spriteSheetWidth = 1024;
const int _spritePad = 2;
const double _rippleStroke = 0.9;

const Color _white = Color(0xFFFFFFFF);
const Color _snow = Color.fromARGB(255, 248, 246, 242);
const Color _snowShade = Color.fromARGB(255, 176, 186, 214);
const Color _snowHighShade = Color.fromARGB(255, 186, 194, 222);
const Color _snowLit = Color.fromARGB(255, 255, 236, 200);
const double _wetRockMix = 0.45;
const double _farSnowOpacity = 0.6;
const double _snowShadeOpacity = 0.92;
const double _snowLitOpacity = 0.16;
const double _highRibOpacity = 0.38;
const double _massifRibOpacity = 0.62;
const double _dotShare = 0.55;
const double _dotWidth = 1.1;
const List<double> _sheetAlphas = <double>[0.96, 0, 0.88, 0.8, 0];
const List<double> _sheetGlossAlphas = <double>[0, 0.97, 0, 0, 0.92];
const double _glossOpacity = 0.28;
const double _sheetHighlight = 9;
const double _fallBodySupersample = 4;
const Color _black = Color(0xFF000000);
const Color _outerBank = Color(0xFF66753F);
const double _outerBankOpacity = 0.32;
const Color _bankStrip = Color(0xFF857A52);
const double _bankStripOpacity = 0.62;

const Rect _world = Rect.fromLTWH(0, 0, meadowWorldWidth, meadowWorldHeight);
const int _ridgeSeed = 101;
const int _stoneSeed = 211;
const int _reedSeed = 307;
const int _spruceSeed = 401;
const int _cloudSeed = 503;
const int _treeSeed = 1009;
const int _seedStride = 7919;
const double _cloudInkWeight = 1.6;
const double _cloudInkStrength = 0.4;
const double _ridgeInkWeight = 0.9;
const double _ridgeInkStrength = 0.45;

bool _takesInk(MeadowShape shape) =>
    shape.strokeWidth == null && !shape.onlyOver && shape.opacity >= 1;

class MeadowMask {
  const MeadowMask({required this.image, required this.rect});

  final Image image;
  final Rect rect;

  Rect get source =>
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
}

class MeadowStarGrid {
  const MeadowStarGrid({
    required this.image,
    required this.rect,
    required this.columns,
    required this.rows,
    required this.layers,
    required this.cell,
  });

  final Image image;
  final Rect rect;
  final int columns;
  final int rows;
  final int layers;
  final double cell;
}

class MeadowAtlasSlot {
  const MeadowAtlasSlot({required this.rect, required this.source});

  final Rect rect;
  final Rect source;
}

class MeadowStreakMask {
  const MeadowStreakMask({
    required this.tile,
    required this.positions,
    required this.texture,
    required this.seconds,
    required this.delay,
    required this.travel,
    required this.pixelsPerUnit,
  });

  final Image tile;
  final List<Offset> positions;
  final List<Offset> texture;
  final double seconds;
  final double delay;
  final double travel;
  final double pixelsPerUnit;

  Vertices tinted(Color colour) => Vertices(
    VertexMode.triangleStrip,
    positions,
    textureCoordinates: texture,
    colors: List<Color>.filled(positions.length, colour),
  );

  Shader shaderAt(double time) {
    final double cycle = (time + delay) / seconds;
    final double shift =
        (travel * (cycle - cycle.floorToDouble()) * pixelsPerUnit) %
        tile.height;
    return ImageShader(
      tile,
      TileMode.clamp,
      TileMode.repeated,
      _affine(1, 0, 0, 1, 0, shift),
      filterQuality: FilterQuality.low,
    );
  }
}

class MeadowFallMasks {
  const MeadowFallMasks({
    required this.fall,
    required this.body,
    required this.pool,
    required this.streaks,
  });

  final MeadowFall fall;
  final MeadowMask body;
  final MeadowMask pool;
  final List<MeadowStreakMask> streaks;
}

class MeadowGrassMasks {
  const MeadowGrassMasks({required this.band, required this.pieces});

  final MeadowGrassBand band;
  final List<MeadowMask> pieces;

  double get sortKey => band.sortKey;

  double get base => band.top + band.height;
}

class MeadowSlabMasks {
  const MeadowSlabMasks({
    required this.sortKey,
    required this.bounds,
    required this.pieces,
    required this.rims,
  });

  final double sortKey;
  final Rect bounds;
  final List<MeadowMask> pieces;
  final List<MeadowSnowRim> rims;

  double get snowDepth => meadowTreeSnowDepth(bounds.bottom);
}

class MeadowSpruceMask {
  const MeadowSpruceMask({
    required this.spruce,
    required this.image,
    required this.rim,
  });

  static const double swayRow = 0.96;

  final MeadowOldSpruce spruce;
  final MeadowMask image;
  final MeadowSnowRim rim;

  double get snowDepth => meadowTreeSnowDepth(swayOrigin.dy);

  double get sortKey => spruce.y;

  Offset get swayOrigin => Offset(
    image.rect.center.dx,
    spruce.y + spruce.frameAtOrigin.top + spruce.frameAtOrigin.height * swayRow,
  );
}

class MeadowMarkSprite {
  const MeadowMarkSprite({required this.source, required this.anchor});

  final Rect source;
  final Offset anchor;
}

class MeadowMarkSprites {
  const MeadowMarkSprites({
    required this.image,
    required this.density,
    required this.glare,
    required this.glints,
    required this.flows,
    required this.ripples,
  });

  final Image image;
  final double density;
  final MeadowMarkSprite glare;
  final List<MeadowMarkSprite> glints;
  final List<MeadowMarkSprite> flows;
  final List<MeadowMarkSprite> ripples;

  RSTransform place(
    MeadowMarkSprite sprite,
    Offset centre, {
    double scale = 1,
  }) => RSTransform.fromComponents(
    rotation: 0,
    scale: scale / density,
    anchorX: sprite.anchor.dx,
    anchorY: sprite.anchor.dy,
    translateX: centre.dx,
    translateY: centre.dy,
  );
}

class MeadowMasks {
  MeadowMasks({
    required MeadowTerrain terrain,
    required List<MeadowGrassBand> grass,
    required this.density,
    this.handDrawn = false,
  }) : _terrain = terrain,
       _plan = _Plan(terrain, grass),
       _items = _mountainItems(terrain.mountains) {
    _frames = _plan.frames(density);
    _waterTops = List<Image?>.filled(_plan.water.length, null);
    _waterPacks = List<Image?>.filled(_plan.water.length, null);
    _fallMasks = List<MeadowFallMasks?>.filled(_plan.falls.length, null);
    _grassMasks = List<MeadowGrassMasks?>.filled(_plan.grass.length, null);
    _slabMasks = List<MeadowSlabMasks?>.filled(_plan.slabs.length, null);
    _cloudImages = List<Image?>.filled(terrain.sky.clouds.length, null);
    _steps = List<void Function()>.unmodifiable(<void Function()>[
      _buildMountainBase,
      _buildRidgeLine,
      _buildNearPack,
      _buildFarPack,
      _buildFogPack,
      _buildGround,
      for (int i = 0; i < _plan.water.length; i++) ...<void Function()>[
        () => _buildWaterTop(i),
        () => _buildWaterPack(i),
      ],
      _packWaterTops,
      _packWaterPacks,
      for (int i = 0; i < _plan.falls.length; i++)
        for (int part = 0; part < _fallPartCount(_plan.falls[i].fall); part++)
          () => _buildFall(i, part),
      for (int i = 0; i < _plan.grass.length; i++)
        for (
          int piece = 0;
          piece < math.max(1, _plan.grass[i].pieces.length);
          piece++
        )
          () => _buildGrass(i, piece),
      for (int i = 0; i < _plan.slabs.length; i++)
        for (
          int cluster = 0;
          cluster < math.max(1, _plan.slabs[i].clusters.length);
          cluster++
        )
          () => _buildSlab(i, cluster),
      if (_plan.spruce != null) _buildSpruce,
      _buildStars,
      for (int i = 0; i < terrain.sky.clouds.length; i++) () => _buildCloud(i),
      _packClouds,
      _buildSprites,
    ]);
  }

  final double density;
  final bool handDrawn;
  final MeadowTerrain _terrain;
  final _Plan _plan;
  final List<_Item> _items;
  late final _Frames _frames;
  late final List<void Function()> _steps;
  final _Paths _paths = _Paths();
  final Set<Image> _held = <Image>{};
  final List<Image> _parts = <Image>[];
  int _next = 0;
  int _imagesMade = 0;
  bool _disposed = false;

  Image? _mountainBase;
  Image? _ridgeLine;
  Image? _nearPack;
  Image? _farPack;
  Image? _fogPack;
  Image? _groundImage;
  late final List<Image?> _waterTops;
  late final List<Image?> _waterPacks;
  Image? _waterTopAtlas;
  Image? _waterPackAtlas;
  List<MeadowAtlasSlot> _waterSlots = const <MeadowAtlasSlot>[];
  late final List<MeadowFallMasks?> _fallMasks;
  late final List<MeadowGrassMasks?> _grassMasks;
  late final List<MeadowSlabMasks?> _slabMasks;
  MeadowSpruceMask? _spruceMask;
  MeadowStarGrid? _starGrid;
  late final List<Image?> _cloudImages;
  Image? _cloudAtlas;
  List<MeadowAtlasSlot> _cloudSlots = const <MeadowAtlasSlot>[];
  MeadowMarkSprites? _sprites;

  int get imagesMade => _imagesMade;

  int get heldBytes => _held.fold<int>(
    0,
    (int total, Image image) =>
        total + image.width * image.height * meadowMaskBytesPerPixel,
  );

  bool get isBuilt => !_disposed && _next >= _steps.length;

  Rect get mountainRect => _frames.mountain.rect;

  Rect get fogRect => _frames.fog.rect;

  Image get mountainBase => _mountainBase!;

  Image get ridgeLine => _ridgeLine!;

  Image get nearPack => _nearPack!;

  Image get farPack => _farPack!;

  Image get fogPack => _fogPack!;

  MeadowMask get ground =>
      MeadowMask(image: _groundImage!, rect: _frames.ground.rect);

  double get groundTop => _plan.groundTop;

  double get lakeFarY => _terrain.water.lakeFarY;

  double get lakeNearY => _terrain.water.lakeNearY;

  Image get waterTops => _waterTopAtlas!;

  Image get waterPacks => _waterPackAtlas!;

  List<MeadowAtlasSlot> get waterSlots => _waterSlots;

  Rect get waterRect =>
      _union(<Rect>[for (final MeadowAtlasSlot slot in _waterSlots) slot.rect]);

  List<MeadowFallMasks> get falls =>
      List<MeadowFallMasks>.unmodifiable(_fallMasks.nonNulls);

  List<MeadowGrassMasks> get grass =>
      List<MeadowGrassMasks>.unmodifiable(_grassMasks.nonNulls);

  List<MeadowSlabMasks> get trees =>
      List<MeadowSlabMasks>.unmodifiable(_slabMasks.nonNulls);

  MeadowSpruceMask? get spruce => _spruceMask;

  MeadowStarGrid get stars => _starGrid!;

  Image get clouds => _cloudAtlas!;

  List<MeadowAtlasSlot> get cloudSlots => _cloudSlots;

  MeadowMarkSprites get sprites => _sprites!;

  List<List<Offset>> get landOutlines => _terrain.sky.nightClip;

  Path get waterPath {
    final MeadowWater water = _terrain.water;
    return Path()
      ..addPath(
        _paths.polygon(water.lakeOutline, water.lakeOutline),
        Offset.zero,
      )
      ..addPath(_paths.band(water.edgeLeft, water.edgeRight), Offset.zero);
  }

  bool step() {
    if (_disposed || isBuilt) {
      return false;
    }
    _steps[_next]();
    _next++;
    return !isBuilt;
  }

  void buildAll() {
    while (step()) {}
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final Image image in _held) {
      image.dispose();
    }
    _held.clear();
    _parts.clear();
    _paths.clear();
  }

  void _packWaterTops() {
    final List<_Frame> frames = _frames.water;
    final List<Rect> sources = _shelved(frames);
    _waterSlots = List<MeadowAtlasSlot>.unmodifiable(<MeadowAtlasSlot>[
      for (int i = 0; i < frames.length; i++)
        MeadowAtlasSlot(rect: frames[i].rect, source: sources[i]),
    ]);
    _waterTopAtlas = _pack(_waterTops, sources);
  }

  void _packWaterPacks() {
    _waterPackAtlas = _pack(_waterPacks, _waterSources);
  }

  List<Rect> get _waterSources => <Rect>[
    for (final MeadowAtlasSlot slot in _waterSlots) slot.source,
  ];

  void _packClouds() {
    final List<_Frame> frames = _frames.clouds;
    final List<Rect> sources = _stacked(frames);
    _cloudSlots = List<MeadowAtlasSlot>.unmodifiable(<MeadowAtlasSlot>[
      for (int i = 0; i < frames.length; i++)
        MeadowAtlasSlot(rect: frames[i].rect, source: sources[i]),
    ]);
    _cloudAtlas = _pack(_cloudImages, sources);
  }

  Image _pack(List<Image?> pieces, List<Rect> sources) {
    final int width = sources
        .map((Rect source) => source.right.ceil())
        .fold<int>(1, math.max);
    final int height = sources
        .map((Rect source) => source.bottom.ceil())
        .fold<int>(1, math.max);
    final PictureRecorder recorder = PictureRecorder();
    final Canvas canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    );
    for (int i = 0; i < pieces.length; i++) {
      canvas.drawImage(pieces[i]!, sources[i].topLeft, Paint());
    }
    final Picture picture = recorder.endRecording();
    final Image atlas = _keep(meadowSnapshot(picture, width, height));
    picture.dispose();
    for (int i = 0; i < pieces.length; i++) {
      _release(pieces[i]);
      pieces[i] = null;
    }
    return atlas;
  }

  void _buildFall(int index, int part) {
    final _FallFrames frames = _frames.falls[index];
    final MeadowFall fall = _plan.falls[index].fall;
    _parts.add(switch (part) {
      0 => _recordFallBody(fall, frames.body),
      1 => _record(frames.pool, (Canvas canvas) {
        _drawShapes(canvas, _poolShapes(fall), _whiteTint);
      }),
      _ => _recordStreakTile(fall.streaks[part - 2], frames.streaks[part - 2]),
    });
    if (_parts.length < _fallPartCount(fall)) {
      return;
    }
    _fallMasks[index] = MeadowFallMasks(
      fall: fall,
      body: MeadowMask(image: _parts[0], rect: frames.body.rect),
      pool: MeadowMask(image: _parts[1], rect: frames.pool.rect),
      streaks: List<MeadowStreakMask>.unmodifiable(<MeadowStreakMask>[
        for (int i = 0; i < fall.streaks.length; i++)
          MeadowStreakMask(
            tile: _parts[2 + i],
            positions: _streakStrip(fall.streaks[i].line, frames.streaks[i]).$1,
            texture: _streakStrip(fall.streaks[i].line, frames.streaks[i]).$2,
            seconds: fall.streaks[i].period,
            delay: fall.streaks[i].delay,
            travel: fall.streaks[i].travel,
            pixelsPerUnit: frames.streaks[i].pixelsPerUnit,
          ),
      ]),
    );
    _parts.clear();
  }

  Image _keep(Image image) {
    _imagesMade++;
    _held.add(image);
    return image;
  }

  void _release(Image? image) {
    if (image != null && _held.remove(image)) {
      image.dispose();
    }
  }

  Image _record(_Frame frame, void Function(Canvas canvas) paint) => _keep(
    _rasterise(frame, (Canvas canvas) {
      _toWorld(canvas, frame);
      paint(canvas);
    }),
  );
  void _buildMountainBase() {
    final _Tint tint = _paletteTint(_horizonPalettes.black);
    _mountainBase = _record(_frames.mountain, (Canvas canvas) {
      _drawInkedRanges(canvas, tint, meadowInkOf);
    });
  }

  void _buildRidgeLine() {
    final List<Offset> ridge = _terrain.mountains.massif.ridge;
    final Rect rect = mountainRect;
    final double column = rect.width / _ridgeColumns;
    final List<double> tops = List<double>.filled(_ridgeColumns, rect.bottom);
    for (int i = 1; i < ridge.length; i++) {
      final Offset from = ridge[i - 1];
      final Offset to = ridge[i];
      final (Offset left, Offset right) = from.dx <= to.dx
          ? (from, to)
          : (to, from);
      final int first = math.max(
        0,
        ((left.dx - rect.left) / column - 0.5).ceil(),
      );
      final int last = math.min(
        _ridgeColumns - 1,
        ((right.dx - rect.left) / column - 0.5).floor(),
      );
      for (int c = first; c <= last; c++) {
        final double x = rect.left + (c + 0.5) * column;
        final double across = right.dx - left.dx;
        final double along = across == 0 ? 0 : (x - left.dx) / across;
        tops[c] = math.min(tops[c], left.dy + (right.dy - left.dy) * along);
      }
    }
    final PictureRecorder recorder = PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    for (int c = 0; c < _ridgeColumns; c++) {
      final int level = ((tops[c] - rect.top) / rect.height * _ridgeLevels)
          .round()
          .clamp(0, _ridgeLevels);
      canvas.drawRect(
        Rect.fromLTWH(c.toDouble(), 0, 1, 1),
        Paint()
          ..color = Color.fromARGB(255, level >> 8, level & 0xFF, 0)
          ..blendMode = BlendMode.src
          ..isAntiAlias = false,
      );
    }
    final Picture picture = recorder.endRecording();
    _ridgeLine = _keep(picture.toImageSync(_ridgeColumns, 1));
    picture.dispose();
  }

  void _drawInkedRanges(
    Canvas canvas,
    _Tint tint,
    Color Function(Color fill) inkOf,
  ) {
    final MeadowInk? ink = _inkFor(_ridgeSeed);
    for (final _Item item in _items) {
      if (item is _Range || item is _Shapes) {
        _drawFixed(canvas, item, tint);
      }
      if (ink != null && item is _Range) {
        final MeadowRange range = item.range;
        ink.outline(
          canvas,
          _paths.polygon(range, range.outline),
          tint(range.topRole, null),
          weight: _ridgeInkWeight,
          strength: _ridgeInkStrength,
          inkOf: inkOf,
        );
      }
    }
  }

  void _buildNearPack() {
    final _Frame frame = _frames.mountain;
    final int facets = _items.indexWhere((_Item item) => item is _Facets);
    final _Tint grey = _greyTint(_horizonPalettes.weights);
    _nearPack = _record(frame, (Canvas canvas) {
      _packBase(canvas, frame.rect);
      _intoChannel(canvas, frame.rect, meadowHorizonChannel, ratio: true, () {
        _drawInkedRanges(canvas, grey, meadowInkShareOf);
      });
      _intoChannel(canvas, frame.rect, meadowHighLeftChannel, () {
        _drawHighFacets(canvas, frame, facets, left: true);
        _drawForestMask(canvas, frame, (Canvas canvas, MeadowShape trees) {
          _drawShape(canvas, trees, _whiteTint);
        });
      });
      _intoChannel(canvas, frame.rect, meadowHighRightChannel, () {
        _drawHighFacets(canvas, frame, facets, left: false);
        _drawForestMask(canvas, frame, _drawTurningTrees);
      });
    });
  }

  void _drawHighFacets(
    Canvas canvas,
    _Frame frame,
    int index, {
    required bool left,
  }) {
    final double foot = _terrain.mountains.highFacets.shadeBottom;
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(frame.rect.left, frame.rect.top, frame.rect.right, foot),
      );
    _drawOverlayMask(canvas, frame, index, left: left);
    canvas.restore();
  }

  void _drawForestMask(
    Canvas canvas,
    _Frame frame,
    void Function(Canvas canvas, MeadowShape trees) draw,
  ) {
    final int index = _items.indexWhere(
      (_Item item) =>
          item is _Shapes && identical(item.shapes, _terrain.mountains.skirt),
    );
    canvas.saveLayer(frame.rect, Paint());
    for (final MeadowShape trees in _terrain.mountains.skirt) {
      draw(canvas, trees);
    }
    _cutCovered(canvas, frame, index);
    canvas.restore();
  }

  void _drawTurningTrees(Canvas canvas, MeadowShape trees) {
    switch ((trees.role, trees.geometry)) {
      case (MeadowRole.fo2, _):
        _drawShape(canvas, trees, _whiteTint);
      case (MeadowRole.fo3, MeadowOutline(:final List<MeadowSegment> segments)):
        _drawTreeRows(canvas, segments);
      case _:
        break;
    }
  }

  void _drawTreeRows(Canvas canvas, List<MeadowSegment> segments) {
    final MeadowRandom random = MeadowRandom(
      meadowItemSeed(_terrain.seed, meadowGoldenPart),
    );
    Path run = Path();
    bool? turning;
    void flush() {
      if (turning case final bool turns) {
        canvas.drawPath(
          run,
          Paint()
            ..color = turns ? _goldenTree : _greenTree
            ..blendMode = BlendMode.src,
        );
      }
      run = Path();
    }

    for (final List<MeadowSegment> tree in _treesOf(segments)) {
      final double foot = tree
          .map((MeadowSegment segment) => segment.to.dy)
          .reduce(math.max);
      final double share = foot > _shoreFoot ? _shoreGolden : _slopeGolden;
      final bool turns = random.next() < share;
      if (turns != turning) {
        flush();
        turning = turns;
      }
      run.addPath(_geometryPath(MeadowOutline(tree)), Offset.zero);
    }
    flush();
  }

  Iterable<List<MeadowSegment>> _treesOf(List<MeadowSegment> segments) sync* {
    List<MeadowSegment> tree = <MeadowSegment>[];
    for (final MeadowSegment segment in segments) {
      if (segment.verb == MeadowVerb.move && tree.isNotEmpty) {
        yield tree;
        tree = <MeadowSegment>[];
      }
      tree.add(segment);
    }
    if (tree.isNotEmpty) {
      yield tree;
    }
  }

  void _buildFarPack() {
    final _Frame frame = _frames.mountain;
    final int facets = _items.lastIndexWhere((_Item item) => item is _Facets);
    _farPack = _record(frame, (Canvas canvas) {
      _packBase(canvas, frame.rect);
      _intoChannel(canvas, frame.rect, meadowMassifLeftChannel, () {
        _drawOverlayMask(canvas, frame, facets, left: true);
      });
      _intoChannel(canvas, frame.rect, meadowMassifRightChannel, () {
        _drawOverlayMask(canvas, frame, facets, left: false);
      });
      _intoChannel(canvas, frame.rect, meadowLandChannel, () {
        final Path land = Path();
        for (final List<Offset> outline in _terrain.sky.nightClip) {
          land.addPolygon(outline, true);
        }
        canvas.drawPath(land, Paint()..color = _white);
      });
    });
  }

  void _buildFogPack() {
    final _Frame frame = _frames.fog;
    final List<int> fogs = <int>[
      for (int i = 0; i < _items.length; i++)
        if (_items[i] is _Fog) i,
    ];
    _fogPack = _record(frame, (Canvas canvas) {
      _packBase(canvas, frame.rect);
      for (int channel = 0; channel < _fogChannels; channel++) {
        _intoChannel(canvas, frame.rect, channel, () {
          _drawOverlayMask(canvas, frame, fogs[channel], left: true);
        });
      }
    });
  }

  void _drawOverlayMask(
    Canvas canvas,
    _Frame frame,
    int index, {
    required bool left,
  }) {
    switch (_items[index]) {
      case _Fog(:final MeadowFogBand band):
        _drawFogBand(canvas, band, _white, 1);
      case _Facets(:final MeadowFacets facets):
        final Paint paint = Paint()..color = _white;
        for (final MeadowOutline outline in left ? facets.left : facets.right) {
          canvas.drawPath(_paths.of(outline), paint);
        }
      case _Range() || _Shapes():
        break;
    }
    _cutCovered(canvas, frame, index);
  }

  void _cutCovered(Canvas canvas, _Frame frame, int index) {
    canvas.saveLayer(frame.rect, Paint()..blendMode = BlendMode.dstOut);
    final Set<MeadowRange> covered = <MeadowRange>{};
    for (final _Item item in _items.skip(index + 1)) {
      switch (item) {
        case _Range(:final MeadowRange range):
          covered.add(range);
          _drawFixed(canvas, item, _whiteTint);
        case _Shapes(:final MeadowRange? inside)
            when inside == null || !covered.contains(inside):
          _drawFixed(canvas, item, _whiteTint);
        case _Shapes() || _Fog() || _Facets():
          break;
      }
    }
    canvas.restore();
  }

  void _drawFixed(Canvas canvas, _Item item, _Tint tint) {
    switch (item) {
      case _Range(:final MeadowRange range):
        canvas.drawPath(
          _paths.polygon(range, range.outline),
          Paint()
            ..shader = Gradient.linear(
              Offset(0, range.gradientTop),
              Offset(0, range.gradientBottom),
              <Color>[tint(range.topRole, null), tint(range.bottomRole, null)],
            ),
        );
      case _Shapes(:final List<MeadowShape> shapes, :final List<Offset>? clip):
        canvas.save();
        if (clip != null) {
          canvas.clipPath(_paths.polygon(clip, clip));
        }
        final bool layered =
            item.opacity < 1 ||
            shapes.any((MeadowShape shape) => shape.onlyOver);
        if (layered) {
          canvas.saveLayer(
            null,
            Paint()..color = Color.fromRGBO(0, 0, 0, item.opacity),
          );
        }
        for (final MeadowShape shape in shapes) {
          _drawShape(canvas, shape, tint);
        }
        if (layered) {
          canvas.restore();
        }
        canvas.restore();
      case _Fog() || _Facets():
        break;
    }
  }

  void _drawShape(
    Canvas canvas,
    MeadowShape shape,
    _Tint tint, {
    BlendMode blendMode = BlendMode.srcOver,
  }) {
    final Color colour = tint(shape.role, shape.colour);
    final Paint paint = Paint()
      ..color = colour.withValues(alpha: colour.a * shape.opacity)
      ..blendMode = shape.onlyOver ? BlendMode.srcATop : blendMode;
    final MeadowShade? shade = shape.shade;
    if (shade != null) {
      paint.shader = _shadeShader(shade, shape.geometry, tint);
    }
    final double? width = shape.strokeWidth;
    if (width != null) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = shape.rounded ? StrokeCap.round : StrokeCap.butt
        ..strokeJoin = shape.rounded ? StrokeJoin.round : StrokeJoin.miter;
    }
    canvas.drawPath(_paths.shape(shape), paint);
  }

  void _drawShapes(Canvas canvas, Iterable<MeadowShape> shapes, _Tint tint) {
    for (final MeadowShape shape in shapes) {
      _drawShape(canvas, shape, tint);
    }
  }

  void _drawFogBand(
    Canvas canvas,
    MeadowFogBand band,
    Color colour,
    double opacity,
  ) {
    canvas.drawRect(
      band.rect,
      Paint()
        ..shader = Gradient.linear(
          Offset(0, band.rect.top),
          Offset(0, band.rect.bottom),
          <Color>[
            for (final double alpha in MeadowFogBand.opacities)
              colour.withValues(alpha: colour.a * alpha * opacity),
          ],
          MeadowFogBand.stops,
        ),
    );
  }

  void _buildGround() {
    final MeadowGroundDressing ground = _terrain.ground;
    final MeadowWater water = _terrain.water;
    final _Frame frame = _frames.ground;
    _groundImage = _record(frame, (Canvas canvas) {
      canvas.drawPath(
        _paths.polygon(ground.groundOutline, ground.groundOutline),
        Paint()
          ..shader = Gradient.linear(
            const Offset(0, _groundGradientTop),
            const Offset(0, meadowWorldHeight),
            <Color>[
              for (final MeadowGradientStop stop in ground.groundStops)
                stop.colour,
            ],
            <double>[
              for (final MeadowGradientStop stop in ground.groundStops)
                stop.offset,
            ],
          ),
      );
      _drawShapes(canvas, ground.mottles, _ownTint);
      _blurred(canvas, frame, _bankBlur, () {
        final Paint bank = Paint()
          ..color = _outerBank.withValues(alpha: _outerBankOpacity);
        canvas
          ..drawPath(_paths.band(water.outerLeft, water.bankLeft), bank)
          ..drawPath(_paths.band(water.bankRight, water.outerRight), bank);
        _drawShapes(canvas, ground.wetShore, _ownTint);
      });
      final Paint strip = Paint()
        ..color = _bankStrip.withValues(alpha: _bankStripOpacity);
      canvas
        ..drawPath(_paths.band(water.bankLeft, water.edgeLeft), strip)
        ..drawPath(_paths.band(water.edgeRight, water.bankRight), strip);
      _drawShapes(canvas, ground.pebbles, _ownTint);
      _drawWaterside(canvas);
    });
  }

  void _drawWaterside(Canvas canvas) {
    final MeadowGroundDressing ground = _terrain.ground;
    _drawShape(canvas, ground.farShore, _ownTint);
    _drawShapes(canvas, ground.streamEdges, _ownTint);
    _drawInkedShapes(canvas, ground.stones, _inkFor(_stoneSeed));
    _drawInkedShapes(canvas, ground.reeds, _inkFor(_reedSeed));
  }

  MeadowInk? _inkFor(int seed) => handDrawn ? MeadowInk(seed: seed) : null;

  void _drawInkedShapes(
    Canvas canvas,
    Iterable<MeadowShape> shapes,
    MeadowInk? ink,
  ) {
    for (final MeadowShape shape in shapes) {
      _drawShape(canvas, shape, _ownTint);
      if (ink == null || !_takesInk(shape)) {
        continue;
      }
      final Path path = _paths.shape(shape);
      final Color fill = _ownTint(shape.role, shape.colour);
      if (shape.shade == null) {
        ink.wash(canvas, path, fill);
      }
      ink.outline(canvas, path, fill);
    }
  }

  void _buildWaterTop(int index) {
    _waterTops[index] = _record(_frames.water[index], _drawWaterside);
  }

  void _buildWaterPack(int index) {
    final MeadowWater water = _terrain.water;
    final _Frame frame = _frames.water[index];
    _waterPacks[index] = _record(frame, (Canvas canvas) {
      final Paint white = Paint()..color = _white;
      _packBase(canvas, frame.rect);
      _intoChannel(canvas, frame.rect, meadowDeepChannel, () {
        _blurred(canvas, frame, _bankBlur, () {
          canvas.drawPath(
            _paths.band(water.innerLeft, water.innerRight),
            white,
          );
        });
      });
      _intoChannel(canvas, frame.rect, meadowShallowChannel, () {
        _blurred(canvas, frame, _bankBlur, () {
          canvas
            ..drawPath(_paths.band(water.edgeLeft, water.halfLeft), white)
            ..drawPath(_paths.band(water.halfRight, water.edgeRight), white);
        });
      });
      _intoChannel(canvas, frame.rect, meadowRippleChannel, () {
        _drawShapes(canvas, _terrain.ground.lakeRipples, _whiteTint);
      });
      canvas.saveLayer(frame.rect, Paint()..blendMode = BlendMode.dstIn);
      canvas
        ..drawPath(_paths.polygon(water.lakeOutline, water.lakeOutline), white)
        ..drawPath(_paths.band(water.edgeLeft, water.edgeRight), white)
        ..restore();
    });
  }

  Image _recordFallBody(MeadowFall fall, _Frame frame) {
    final Path sheet = _paths.polygon(fall.sheet, fall.sheet);
    final Path gloss = _paths.polygon(fall.gloss, fall.gloss);
    final double highlight =
        meadowTenth(
          math.min(0.2, _sheetHighlight / (fall.base - fall.top)) * 100,
        ) /
        100;
    final List<double> stops = <double>[0, highlight, 0.45, 0.86, 1];
    Paint fill(List<double> alphas) => Paint()
      ..shader = Gradient.linear(
        Offset(0, meadowTenth(fall.top)),
        Offset(0, meadowTenth(fall.base)),
        <Color>[
          for (final double alpha in alphas) _white.withValues(alpha: alpha),
        ],
        stops,
      );
    final Paint glaze = Paint()
      ..color = _white.withValues(alpha: _glossOpacity);
    return _record(frame, (Canvas canvas) {
      _packBase(canvas, frame.rect);
      _intoChannel(canvas, frame.rect, meadowSheetChannel, () {
        canvas
          ..drawPath(sheet, fill(_sheetAlphas))
          ..drawPath(
            gloss,
            Paint()
              ..color = glaze.color
              ..blendMode = BlendMode.dstOut,
          );
      });
      _intoChannel(canvas, frame.rect, meadowGlossChannel, () {
        canvas
          ..drawPath(sheet, fill(_sheetGlossAlphas))
          ..drawPath(gloss, glaze);
      });
    });
  }

  Image _recordStreakTile(MeadowStreak streak, _StreakFrame frame) {
    final MeadowShape shape = streak.shape;
    final double radius = frame.stroke * frame.density / 2;
    final double along = frame.stroke / 2 * frame.pixelsPerUnit;
    final double dash = shape.dash.first * frame.pixelsPerUnit;
    final double centre = frame.width / 2;
    return _keep(
      _rasterise(frame.frame, (Canvas canvas) {
        final Paint paint = Paint()
          ..color = _white.withValues(alpha: shape.opacity);
        for (final double shift in <double>[
          -frame.height.toDouble(),
          0,
          frame.height.toDouble(),
        ]) {
          canvas.drawRRect(
            RRect.fromLTRBXY(
              centre - radius,
              shift - along,
              centre + radius,
              shift + dash + along,
              radius,
              along,
            ),
            paint,
          );
        }
      }),
    );
  }

  (List<Offset>, List<Offset>) _streakStrip(
    List<Offset> line,
    _StreakFrame frame,
  ) {
    final double half = frame.width / frame.density / 2;
    final List<Offset> positions = <Offset>[];
    final List<Offset> texture = <Offset>[];
    double travelled = 0;
    for (int i = 0; i < line.length; i++) {
      if (i > 0) {
        travelled += (line[i] - line[i - 1]).distance;
      }
      final Offset tangent =
          line[math.min(i + 1, line.length - 1)] - line[math.max(i - 1, 0)];
      final double length = tangent.distance;
      final Offset normal = length == 0
          ? const Offset(1, 0)
          : Offset(-tangent.dy / length, tangent.dx / length);
      final double v = travelled * frame.pixelsPerUnit;
      positions
        ..add(line[i] + normal * half)
        ..add(line[i] - normal * half);
      texture
        ..add(Offset(0, v))
        ..add(Offset(frame.width.toDouble(), v));
    }
    return (
      List<Offset>.unmodifiable(positions),
      List<Offset>.unmodifiable(texture),
    );
  }

  void _buildGrass(int index, int piece) {
    final _GrassPlan plan = _plan.grass[index];
    final MeadowGrassBand band = plan.band;
    final List<_Frame> frames = _frames.grass[index];
    if (piece < plan.pieces.length) {
      _parts.add(
        _record(frames[piece], (Canvas canvas) {
          for (int shade = 0; shade < band.colours.length; shade++) {
            final Path blades = Path();
            for (final MeadowGrassStroke stroke
                in plan.pieces[piece].strokes[shade]) {
              blades
                ..moveTo(stroke.start.dx, stroke.start.dy)
                ..quadraticBezierTo(
                  stroke.control.dx,
                  stroke.control.dy,
                  stroke.end.dx,
                  stroke.end.dy,
                );
            }
            canvas.drawPath(
              blades,
              Paint()
                ..color = band.colours[shade]
                ..style = PaintingStyle.stroke
                ..strokeWidth = band.strokeWidth
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round,
            );
          }
        }),
      );
    }
    if (piece + 1 < plan.pieces.length) {
      return;
    }
    _grassMasks[index] = MeadowGrassMasks(
      band: band,
      pieces: List<MeadowMask>.unmodifiable(<MeadowMask>[
        for (int i = 0; i < plan.pieces.length; i++)
          MeadowMask(image: _parts[i], rect: frames[i].rect),
      ]),
    );
    _parts.clear();
  }

  void _buildSlab(int index, int cluster) {
    final _SlabPlan plan = _plan.slabs[index];
    final List<_Frame> frames = _frames.slabs[index];
    if (cluster < plan.clusters.length) {
      _parts.add(
        _record(frames[cluster], (Canvas canvas) {
          final MeadowInk? ink = _inkFor(
            _treeSeed + index * _seedStride + cluster,
          );
          for (final MeadowTree tree in plan.clusters[cluster].trees) {
            _drawInkedShapes(canvas, tree.art, ink);
          }
        }),
      );
    }
    if (cluster + 1 < plan.clusters.length) {
      return;
    }
    _slabMasks[index] = MeadowSlabMasks(
      sortKey: plan.sortKey,
      bounds: plan.bounds,
      pieces: List<MeadowMask>.unmodifiable(<MeadowMask>[
        for (int i = 0; i < plan.clusters.length; i++)
          MeadowMask(image: _parts[i], rect: frames[i].rect),
      ]),
      rims: List<MeadowSnowRim>.unmodifiable(<MeadowSnowRim>[
        for (final _Cluster cluster in plan.clusters)
          MeadowSnowRim.over(<MeadowSnowEdge>[
            for (final MeadowTree tree in cluster.trees)
              ...meadowTreeEdges(tree.art),
          ], depth: meadowTreeSnowDepth(plan.bounds.bottom)),
      ]),
    );
    _parts.clear();
  }

  void _buildSpruce() {
    final MeadowOldSpruce spruce = _terrain.forest.oldSpruce!;
    final _Frame frame = _frames.spruce!;
    _spruceMask = MeadowSpruceMask(
      spruce: spruce,
      image: MeadowMask(
        image: _record(frame, (Canvas canvas) {
          canvas.translate(spruce.x, spruce.y);
          _drawInkedShapes(canvas, spruce.artAtOrigin, _inkFor(_spruceSeed));
        }),
        rect: frame.rect,
      ),
      rim: MeadowSnowRim.over(
        meadowTreeEdges(spruce.artAtOrigin, at: Offset(spruce.x, spruce.y)),
        depth: meadowTreeSnowDepth(spruce.y),
      ),
    );
  }

  void _buildStars() {
    final Rect area = _plan.stars;
    final double cell = math.max(
      meadowStarCellLeast,
      2 * (meadowStarRadiusMost + meadowStarCoverReach / density),
    );
    final int columns = math.max(1, (area.width / cell).ceil());
    final int rows = math.max(1, (area.height / cell).ceil());
    final Map<int, int> taken = <int, int>{};
    final List<(int, int, int, MeadowStar)> placed =
        <(int, int, int, MeadowStar)>[];
    for (final MeadowStar star in _terrain.sky.stars) {
      final Offset local = star.centre - area.topLeft;
      final int column = (local.dx / cell).floor().clamp(0, columns - 1);
      final int row = (local.dy / cell).floor().clamp(0, rows - 1);
      final int key = row * columns + column;
      final int layer = taken[key] ?? 0;
      taken[key] = layer + 1;
      placed.add((column, row, layer, star));
    }
    final int layers = taken.values.fold<int>(1, math.max);
    final PictureRecorder recorder = PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    for (final (int column, int row, int layer, MeadowStar star) in placed) {
      final Offset local = star.centre - area.topLeft;
      canvas.drawRect(
        Rect.fromLTWH(column.toDouble(), (layer * rows + row).toDouble(), 1, 1),
        Paint()
          ..isAntiAlias = false
          ..blendMode = BlendMode.src
          ..color = Color.from(
            alpha: MeadowStar.colour.a * star.opacity,
            red: (local.dx / cell - column).clamp(0.0, 1.0),
            green: (local.dy / cell - row).clamp(0.0, 1.0),
            blue: (star.radius / meadowStarRadiusMost).clamp(0.0, 1.0),
          ),
      );
    }
    final Picture picture = recorder.endRecording();
    final Image image = _keep(meadowSnapshot(picture, columns, rows * layers));
    picture.dispose();
    _starGrid = MeadowStarGrid(
      image: image,
      rect: Rect.fromLTWH(area.left, area.top, columns * cell, rows * cell),
      columns: columns,
      rows: rows,
      layers: layers,
      cell: cell,
    );
  }

  void _buildCloud(int index) {
    final MeadowCloud cloud = _terrain.sky.clouds[index];
    _cloudImages[index] = _record(_frames.clouds[index], (Canvas canvas) {
      canvas.saveLayer(
        null,
        Paint()..color = Color.fromRGBO(0, 0, 0, cloud.opacity),
      );
      final Paint white = Paint()..color = _white;
      for (final MeadowEllipse puff in cloud.puffs) {
        canvas.drawPath(_paths.of(puff), white);
      }
      final MeadowInk? ink = _inkFor(_cloudSeed + index);
      if (ink != null) {
        Path? outline;
        for (final MeadowEllipse puff in cloud.puffs) {
          final Path shape = _paths.of(puff);
          outline = outline == null
              ? shape
              : Path.combine(PathOperation.union, outline, shape);
        }
        if (outline != null) {
          canvas.save();
          canvas.clipPath(outline);
          ink.outline(
            canvas,
            outline,
            _white,
            weight: _cloudInkWeight,
            strength: _cloudInkStrength,
          );
          canvas.restore();
        }
      }
      canvas.restore();
    });
  }

  void _buildSprites() {
    final _SpriteSheet sheet = _frames.sprites;
    final Image image = _keep(
      _rasterise(sheet.frame, (Canvas canvas) {
        for (int i = 0; i < sheet.sprites.length; i++) {
          final MeadowMarkSprite sprite = sheet.sprites[i];
          final MeadowEllipse ellipse = _plan.sprites[i].ellipse;
          canvas
            ..save()
            ..translate(sprite.anchor.dx, sprite.anchor.dy)
            ..scale(sheet.frame.density);
          final Rect oval = Rect.fromCenter(
            center: Offset.zero,
            width: ellipse.radiusX * 2,
            height: ellipse.radiusY * 2,
          );
          canvas.drawOval(
            oval,
            _plan.sprites[i].ring
                ? (Paint()
                    ..color = _white
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = _rippleStroke)
                : (Paint()..color = _white),
          );
          canvas.restore();
        }
      }),
    );
    List<MeadowMarkSprite> of(_SpriteKind kind) =>
        List<MeadowMarkSprite>.unmodifiable(<MeadowMarkSprite>[
          for (int i = 0; i < sheet.sprites.length; i++)
            if (_plan.sprites[i].kind == kind) sheet.sprites[i],
        ]);
    _sprites = MeadowMarkSprites(
      image: image,
      density: sheet.frame.density,
      glare: of(_SpriteKind.glare).single,
      glints: of(_SpriteKind.glint),
      flows: of(_SpriteKind.flow),
      ripples: of(_SpriteKind.ripple),
    );
  }
}

int _fallPartCount(MeadowFall fall) => 2 + fall.streaks.length;

List<Rect> _stacked(List<_Frame> frames) {
  final List<Rect> sources = <Rect>[];
  int top = meadowAtlasPad;
  for (final _Frame frame in frames) {
    sources.add(
      Rect.fromLTWH(
        meadowAtlasPad.toDouble(),
        top.toDouble(),
        frame.width.toDouble(),
        frame.height.toDouble(),
      ),
    );
    top += frame.height + meadowAtlasPad;
  }
  return List<Rect>.unmodifiable(sources);
}

List<Rect> _shelved(List<_Frame> frames) {
  final int widest = frames
      .map((_Frame frame) => frame.width)
      .fold(0, math.max);
  final List<Rect> sources = <Rect>[];
  int left = meadowAtlasPad;
  int top = meadowAtlasPad;
  int shelf = 0;
  for (final _Frame frame in frames) {
    if (left + frame.width > meadowAtlasPad + widest) {
      left = meadowAtlasPad;
      top += shelf + meadowAtlasPad;
      shelf = 0;
    }
    sources.add(
      Rect.fromLTWH(
        left.toDouble(),
        top.toDouble(),
        frame.width.toDouble(),
        frame.height.toDouble(),
      ),
    );
    left += frame.width + meadowAtlasPad;
    shelf = math.max(shelf, frame.height);
  }
  return List<Rect>.unmodifiable(sources);
}

const int _fogChannels = 2;

typedef _Tint = Color Function(MeadowRole? role, Color? colour);

Color _whiteTint(MeadowRole? role, Color? colour) => _white;

Color _ownTint(MeadowRole? role, Color? colour) => colour ?? _black;

_Tint _paletteTint(MeadowPalette palette) =>
    (MeadowRole? role, Color? colour) =>
        role == null ? colour ?? _black : _roleColour(palette, role);

_Tint _greyTint(Map<MeadowRole, double> weights) =>
    (MeadowRole? role, Color? colour) {
      final double weight = role == null ? 0 : weights[role] ?? 0;
      return Color.from(alpha: 1, red: weight, green: weight, blue: weight);
    };

Color _roleColour(MeadowPalette palette, MeadowRole role) => switch (role) {
  MeadowRole.m0 => palette.m0,
  MeadowRole.m0b => palette.m0b,
  MeadowRole.m1t => palette.m1t,
  MeadowRole.m1b => palette.m1b,
  MeadowRole.r1 => palette.r1,
  MeadowRole.r2 => palette.r2,
  MeadowRole.snow => palette.snow,
  MeadowRole.lit => palette.lit,
  MeadowRole.shade => palette.shade,
  MeadowRole.m1d => palette.m1d,
  MeadowRole.rS => palette.rS,
  MeadowRole.rL => palette.rL,
  MeadowRole.scr => palette.scr,
  MeadowRole.fo1 => palette.fo1,
  MeadowRole.fo2 => palette.fo2,
  MeadowRole.fo3 => palette.fo3,
  MeadowRole.wf => palette.wf,
  MeadowRole.wfHi => palette.wfHi,
  MeadowRole.fog => palette.fog,
  MeadowRole.lkHi => palette.lkHi,
  MeadowRole.wetRock => Color.lerp(palette.rS, palette.fo3, _wetRockMix)!,
};

class _HorizonPalettes {
  _HorizonPalettes()
    : black = _horizonPalette(_black),
      weights = _weights(_horizonPalette(_black), _horizonPalette(_white));

  final MeadowPalette black;
  final Map<MeadowRole, double> weights;

  static Map<MeadowRole, double> _weights(
    MeadowPalette black,
    MeadowPalette white,
  ) => Map<MeadowRole, double>.unmodifiable(<MeadowRole, double>{
    for (final MeadowRole role in MeadowRole.values)
      role: _weight(_roleColour(black, role), _roleColour(white, role)),
  });

  static double _weight(Color black, Color white) =>
      ((white.r - black.r) + (white.g - black.g) + (white.b - black.b)) / 3;
}

final _HorizonPalettes _horizonPalettes = _HorizonPalettes();

MeadowPalette _horizonPalette(Color horizon) => MeadowPalette.from(
  sky: SkyScene(
    sunAltitude: 0,
    moonAltitude: 0,
    gradient: SkyGradient(top: horizon, middle: horizon, horizon: horizon),
    night: 0,
    warm: 0,
    low: 0,
    sunX: 0.5,
    sunY: 0.5,
    sunColour: horizon,
    warmGlow: horizon,
    moonX: 0.5,
    moonY: 0.5,
    moonUp: false,
    moonFraction: 0,
    moonPhase: 0,
    moonOpacity: 0,
    moonGlowAlpha: 0,
    moonShadeOffset: 0,
    moonPool: horizon,
    nightEdge: horizon,
    warmTint: null,
    starsOpacity: 0,
    hazeOpacity: 0,
    firefliesOpacity: 0,
    dayLifeOpacity: 0,
    captionColour: horizon,
    phaseName: '',
  ),
  morning: false,
  heavyShare: 0,
);

ColorFilter _colourMatrix(
  List<double> red,
  List<double> green,
  List<double> blue,
  List<double> alpha,
) => ColorFilter.matrix(<double>[...red, ...green, ...blue, ...alpha]);

ColorFilter _maskInto(int channel) => _colourMatrix(
  <double>[channel == 0 ? 1 : 0, 0, 0, 0, 0],
  <double>[channel == 1 ? 1 : 0, 0, 0, 0, 0],
  <double>[channel == 2 ? 1 : 0, 0, 0, 0, 0],
  <double>[0, 0, 0, 1, 0],
);

ColorFilter _ratioInto(int channel) => _colourMatrix(
  <double>[channel == 0 ? 1 : 0, 0, 0, 0, 0],
  <double>[channel == 1 ? 1 : 0, 0, 0, 0, 0],
  <double>[channel == 2 ? 1 : 0, 0, 0, 0, 0],
  <double>[0, 0, 0, 0, 255],
);

Float64List _affine(
  double xx,
  double yx,
  double xy,
  double yy,
  double dx,
  double dy,
) => Float64List(16)
  ..[0] = xx
  ..[1] = yx
  ..[4] = xy
  ..[5] = yy
  ..[10] = 1
  ..[12] = dx
  ..[13] = dy
  ..[15] = 1;

void _packBase(Canvas canvas, Rect bounds) {
  canvas.drawRect(bounds, Paint()..color = _black);
}

void _intoChannel(
  Canvas canvas,
  Rect bounds,
  int channel,
  void Function() draw, {
  bool ratio = false,
}) {
  canvas.saveLayer(
    bounds,
    Paint()
      ..blendMode = BlendMode.plus
      ..colorFilter = ratio ? _ratioInto(channel) : _maskInto(channel),
  );
  draw();
  canvas.restore();
}

void _toWorld(Canvas canvas, _Frame frame) {
  canvas
    ..scale(frame.density)
    ..translate(-frame.origin.dx, -frame.origin.dy);
}

void _blurred(Canvas canvas, _Frame frame, double sigma, void Function() draw) {
  final double pixels = sigma * frame.density;
  canvas
    ..save()
    ..translate(frame.origin.dx, frame.origin.dy)
    ..scale(1 / frame.density)
    ..saveLayer(
      frame.pixels.inflate(pixels * _blurReach),
      Paint()
        ..imageFilter = ImageFilter.blur(
          sigmaX: pixels,
          sigmaY: pixels,
          tileMode: TileMode.decal,
        ),
    )
    ..scale(frame.density)
    ..translate(-frame.origin.dx, -frame.origin.dy);
  draw();
  canvas
    ..restore()
    ..restore();
}

Image _rasterise(_Frame frame, void Function(Canvas canvas) paint) {
  final PictureRecorder recorder = PictureRecorder();
  paint(Canvas(recorder, frame.pixels));
  final Picture picture = recorder.endRecording();
  final Image image = meadowSnapshot(picture, frame.width, frame.height);
  picture.dispose();
  return image;
}

sealed class _Item {
  const _Item();
}

class _Range extends _Item {
  const _Range(this.range);

  final MeadowRange range;
}

class _Shapes extends _Item {
  const _Shapes(this.shapes, {this.clip, this.opacity = 1, this.inside});

  final List<MeadowShape> shapes;
  final List<Offset>? clip;
  final double opacity;
  final MeadowRange? inside;
}

class _Fog extends _Item {
  const _Fog(this.band);

  final MeadowFogBand band;
}

class _Facets extends _Item {
  const _Facets(this.facets);

  final MeadowFacets facets;
}

List<MeadowShape> _snowShapes(
  MeadowSnow snow,
  MeadowFacets facets, {
  required Color shade,
  required MeadowRole rock,
  required double ribOpacity,
}) {
  final List<List<Offset>> outlines = <List<Offset>>[
    ...snow.body,
    ...snow.fringe,
    ...snow.ledges,
    for (final MeadowSnowTongue tongue in snow.tongues) tongue.outline,
  ];
  if (outlines.isEmpty) {
    return const <MeadowShape>[];
  }
  return List<MeadowShape>.unmodifiable(<MeadowShape>[
    for (final List<Offset> outline in outlines)
      MeadowShape.fill(MeadowOutline.polygon(outline), colour: _snow),
    for (final MeadowOutline outline in facets.right)
      MeadowShape.fill(
        outline,
        colour: shade,
        opacity: _snowShadeOpacity,
        onlyOver: true,
      ),
    for (final MeadowOutline outline in facets.left)
      MeadowShape.fill(
        outline,
        colour: _snowLit,
        opacity: _snowLitOpacity,
        onlyOver: true,
      ),
    for (final List<Offset> rib in snow.ribs)
      MeadowShape.fill(
        MeadowOutline.polygon(rib),
        role: rock,
        opacity: ribOpacity,
      ),
    if (snow.dots.isNotEmpty)
      MeadowShape.stroke(
        MeadowOutline(
          List<MeadowSegment>.unmodifiable(<MeadowSegment>[
            for (final MeadowSnowDot dot in snow.dots) ...<MeadowSegment>[
              MeadowSegment.move(dot.from),
              MeadowSegment.line(dot.to),
            ],
          ]),
        ),
        width: _dotWidth,
        role: rock,
        opacity: ribOpacity * _dotShare,
        rounded: true,
      ),
  ]);
}

List<_Item> _mountainItems(MeadowMountains mountains) {
  final MeadowMountainSnow snow = mountains.snow;
  return List<_Item>.unmodifiable(<_Item>[
    _Range(mountains.far),
    _Shapes(
      List<MeadowShape>.unmodifiable(<MeadowShape>[
        for (final List<Offset> outline in <List<Offset>>[
          ...snow.far.body,
          ...snow.far.fringe,
        ])
          MeadowShape.fill(MeadowOutline.polygon(outline), colour: _snow),
      ]),
      clip: mountains.far.outline,
      opacity: _farSnowOpacity,
      inside: mountains.far,
    ),
    _Fog(mountains.fogBands[0]),
    _Range(mountains.high),
    _Shapes(
      _snowShapes(
        snow.high,
        mountains.highFacets,
        shade: _snowHighShade,
        rock: MeadowRole.m1d,
        ribOpacity: _highRibOpacity,
      ),
      clip: mountains.high.outline,
      inside: mountains.high,
    ),
    _Facets(mountains.highFacets),
    _Shapes(<MeadowShape>[mountains.highGullies]),
    _Fog(mountains.fogBands[1]),
    _Range(mountains.massif),
    _Shapes(
      mountains.strata.shapes,
      clip: mountains.strata.clip,
      opacity: mountains.strata.opacity,
      inside: mountains.massif,
    ),
    _Shapes(
      <MeadowShape>[for (final MeadowFall fall in mountains.falls) fall.alcove],
      clip: mountains.massif.outline,
      inside: mountains.massif,
    ),
    _Shapes(
      _snowShapes(
        snow.massif,
        mountains.massifFacets,
        shade: _snowShade,
        rock: MeadowRole.rS,
        ribOpacity: _massifRibOpacity,
      ),
      clip: mountains.massif.outline,
      inside: mountains.massif,
    ),
    _Shapes(
      mountains.scree.shapes,
      clip: mountains.scree.clip,
      opacity: mountains.scree.opacity,
    ),
    _Shapes(mountains.couloirs),
    _Facets(mountains.massifFacets),
    _Shapes(<MeadowShape>[mountains.massifGullies]),
    _Shapes(<MeadowShape>[
      for (final MeadowFall fall in mountains.falls) ...fall.streamShapes,
    ]),
    _Shapes(mountains.skirt),
    _Shapes(<MeadowShape>[
      for (final MeadowFall fall in mountains.falls) ...fall.gorge,
    ]),
    _Fog(mountains.fogBands[2]),
  ]);
}

List<MeadowShape> _poolShapes(MeadowFall fall) {
  final double fx = fall.footX;
  final double fy = fall.base;
  final double fw = fall.footWidth;
  return List<MeadowShape>.unmodifiable(<MeadowShape>[
    MeadowShape.shaded(
      MeadowEllipse(
        centre: Offset(fx, fy + 1),
        radiusX: fw * 4.8,
        radiusY: fw * 1.15,
      ),
      const MeadowShade.radial(
        stops: <MeadowShadeStop>[
          MeadowShadeStop(0, 0.7, role: MeadowRole.wfHi),
          MeadowShadeStop(0.55, 0.28, role: MeadowRole.wfHi),
          MeadowShadeStop(1, 0, role: MeadowRole.wfHi),
        ],
      ),
    ),
    MeadowShape.fill(
      MeadowEllipse(
        centre: Offset(fx, fy + 1),
        radiusX: fw * 3.1,
        radiusY: fw * 0.68,
      ),
      role: MeadowRole.wfHi,
      opacity: 0.8,
    ),
    MeadowShape.fill(
      MeadowEllipse(
        centre: Offset(fx, fy + 0.5),
        radiusX: fw * 1.5,
        radiusY: fw * 0.38,
      ),
      role: MeadowRole.wfHi,
      opacity: 0.95,
    ),
    MeadowShape.stroke(
      MeadowOutline(
        List<MeadowSegment>.unmodifiable(<MeadowSegment>[
          MeadowSegment.move(Offset(fx - fw * 4.6, fy + 2.6)),
          MeadowSegment.line(Offset(fx - fw * 3.5, fy + 2.6)),
          MeadowSegment.move(Offset(fx + fw * 3.4, fy + 3.1)),
          MeadowSegment.line(Offset(fx + fw * 4.7, fy + 3.1)),
          MeadowSegment.move(Offset(fx - fw * 2.2, fy + 4.2)),
          MeadowSegment.line(Offset(fx - fw * 1.3, fy + 4.2)),
        ]),
      ),
      width: 0.8,
      role: MeadowRole.wfHi,
      opacity: 0.5,
      rounded: true,
    ),
  ]);
}

Shader _shadeShader(MeadowShade shade, MeadowGeometry geometry, _Tint tint) {
  final List<Color> colours = <Color>[
    for (final MeadowShadeStop stop in shade.stops)
      () {
        final Color colour = tint(stop.role, stop.colour);
        return colour.withValues(alpha: colour.a * stop.opacity);
      }(),
  ];
  final List<double> offsets = <double>[
    for (final MeadowShadeStop stop in shade.stops) stop.offset,
  ];
  if (!shade.radial) {
    return Gradient.linear(
      Offset(0, shade.from),
      Offset(0, shade.to),
      colours,
      offsets,
    );
  }
  final Rect box = _geometryBounds(geometry);
  final double radius = math.max(box.width / 2, 1e-6);
  final double squash = box.height / 2 / radius;
  return Gradient.radial(
    box.center,
    radius,
    colours,
    offsets,
    TileMode.clamp,
    Float64List.fromList(<double>[
      1,
      0,
      0,
      0,
      0,
      squash,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      box.center.dy * (1 - squash),
      0,
      1,
    ]),
  );
}

class _Paths {
  final Map<Object, Path> _cache = <Object, Path>{};
  final Map<Object, Path> _dashed = <Object, Path>{};

  Path of(MeadowGeometry geometry) =>
      _cache.putIfAbsent(geometry, () => _geometryPath(geometry));

  Path shape(MeadowShape shape) => shape.isStroke && shape.dash.isNotEmpty
      ? _dashed.putIfAbsent(shape, () => _dash(of(shape.geometry), shape.dash))
      : of(shape.geometry);

  Path polygon(Object key, List<Offset> points) =>
      _cache.putIfAbsent(key, () => Path()..addPolygon(points, true));

  Path band(List<Offset> first, List<Offset> second) => _cache.putIfAbsent((
    first,
    second,
  ), () => Path()..addPolygon(<Offset>[...first, ...second.reversed], true));

  void clear() {
    _cache.clear();
    _dashed.clear();
  }
}

Path _geometryPath(MeadowGeometry geometry) {
  switch (geometry) {
    case MeadowEllipse():
      final Rect oval = Rect.fromCenter(
        center: geometry.rotation == 0 ? geometry.centre : Offset.zero,
        width: geometry.radiusX * 2,
        height: geometry.radiusY * 2,
      );
      final Path path = Path()..addOval(oval);
      if (geometry.rotation == 0) {
        return path;
      }
      final double cos = math.cos(geometry.rotation);
      final double sin = math.sin(geometry.rotation);
      return path.transform(
        _affine(cos, sin, -sin, cos, geometry.centre.dx, geometry.centre.dy),
      );
    case MeadowOutline():
      final Path path = Path();
      for (final MeadowSegment segment in geometry.segments) {
        switch (segment.verb) {
          case MeadowVerb.move:
            path.moveTo(segment.to.dx, segment.to.dy);
          case MeadowVerb.line:
            path.lineTo(segment.to.dx, segment.to.dy);
          case MeadowVerb.quad:
            path.quadraticBezierTo(
              segment.control1!.dx,
              segment.control1!.dy,
              segment.to.dx,
              segment.to.dy,
            );
          case MeadowVerb.cubic:
            path.cubicTo(
              segment.control1!.dx,
              segment.control1!.dy,
              segment.control2!.dx,
              segment.control2!.dy,
              segment.to.dx,
              segment.to.dy,
            );
          case MeadowVerb.close:
            path.close();
        }
      }
      return path;
  }
}

Path _dash(Path source, List<double> pattern) {
  final List<double> dashes = pattern.length.isOdd
      ? <double>[...pattern, ...pattern]
      : pattern;
  final double period = dashes.fold<double>(0, (double a, double b) => a + b);
  if (period <= 0) {
    return source;
  }
  final Path dashed = Path();
  for (final PathMetric metric in source.computeMetrics()) {
    double distance = 0;
    int index = 0;
    while (distance < metric.length) {
      final double end = math.min(distance + dashes[index], metric.length);
      if (index.isEven && end > distance) {
        dashed.addPath(metric.extractPath(distance, end), Offset.zero);
      }
      distance += dashes[index];
      index = (index + 1) % dashes.length;
    }
  }
  return dashed;
}

Rect _union(Iterable<Rect> rects) =>
    rects.reduce((Rect a, Rect b) => a.expandToInclude(b));

Iterable<Rect> _boundsOf(Iterable<MeadowShape> shapes) =>
    shapes.map(_shapeBounds);

Rect _pointBounds(Iterable<Offset> points) {
  double left = double.infinity;
  double top = double.infinity;
  double right = double.negativeInfinity;
  double bottom = double.negativeInfinity;
  for (final Offset point in points) {
    left = math.min(left, point.dx);
    top = math.min(top, point.dy);
    right = math.max(right, point.dx);
    bottom = math.max(bottom, point.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

Rect _geometryBounds(MeadowGeometry geometry) => switch (geometry) {
  MeadowEllipse(
    :final Offset centre,
    :final double radiusX,
    :final double radiusY,
    :final double rotation,
  ) =>
    rotation == 0
        ? Rect.fromCenter(
            center: centre,
            width: radiusX * 2,
            height: radiusY * 2,
          )
        : Rect.fromCircle(center: centre, radius: math.max(radiusX, radiusY)),
  MeadowOutline(:final List<MeadowSegment> segments) => _pointBounds(<Offset>[
    for (final MeadowSegment segment in segments)
      if (segment.verb != MeadowVerb.close) ...<Offset>[
        segment.to,
        ?segment.control1,
        ?segment.control2,
      ],
  ]),
};

Rect _shapeBounds(MeadowShape shape) =>
    _geometryBounds(shape.geometry).inflate((shape.strokeWidth ?? 0) / 2 + 1);

Rect _shapesBounds(Iterable<MeadowShape> shapes) =>
    _union(shapes.map(_shapeBounds));

class _Frame {
  _Frame(Rect bounds, this.density)
    : origin = bounds.topLeft,
      width = math.max(1, (bounds.width * density).ceil()),
      height = math.max(1, (bounds.height * density).ceil());

  factory _Frame.within(_Frame grid, Rect bounds) => _Frame._on(
    grid,
    bounds,
    (double top) => top.floor(),
    (double b) => b.ceil(),
  );

  factory _Frame.snapped(_Frame grid, Rect bounds) => _Frame._on(
    grid,
    bounds,
    (double top) => top.round(),
    (double b) => b.round(),
  );

  factory _Frame._on(
    _Frame grid,
    Rect bounds,
    int Function(double row) top,
    int Function(double row) bottom,
  ) {
    final double density = grid.density;
    final int left = ((bounds.left - grid.origin.dx) * density).floor();
    final int right = ((bounds.right - grid.origin.dx) * density).ceil();
    final int first = top((bounds.top - grid.origin.dy) * density);
    final int last = bottom((bounds.bottom - grid.origin.dy) * density);
    return _Frame._(
      grid.origin + Offset(left / density, first / density),
      density,
      math.max(1, right - left),
      math.max(1, last - first),
    );
  }

  const _Frame._(this.origin, this.density, this.width, this.height);

  final Offset origin;
  final double density;
  final int width;
  final int height;

  Rect get rect =>
      Rect.fromLTWH(origin.dx, origin.dy, width / density, height / density);

  Rect get pixels => Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

  int get bytes => width * height * meadowMaskBytesPerPixel;

  double row(double y) => (y - origin.dy) * density;
}

class _StreakFrame {
  _StreakFrame(this.stroke, double period, this.density)
    : width = math.max(3, (stroke * density).ceil() + 2),
      height = math.max(2, (period * density).round()),
      pixelsPerUnit = math.max(2, (period * density).round()) / period;

  final double stroke;
  final double density;
  final int width;
  final int height;
  final double pixelsPerUnit;

  _Frame get frame => _Frame._(Offset.zero, density, width, height);

  int get bytes => width * height * meadowMaskBytesPerPixel;
}

class _FallFrames {
  const _FallFrames({
    required this.body,
    required this.pool,
    required this.streaks,
  });

  final _Frame body;
  final _Frame pool;
  final List<_StreakFrame> streaks;

  int get bytes =>
      body.bytes * 2 +
      pool.bytes +
      streaks.fold<int>(0, (int total, _StreakFrame s) => total + s.bytes);
}

class _SpriteSheet {
  const _SpriteSheet({required this.frame, required this.sprites});

  final _Frame frame;
  final List<MeadowMarkSprite> sprites;
}

class _Frames {
  const _Frames({
    required this.mountain,
    required this.fog,
    required this.ground,
    required this.water,
    required this.falls,
    required this.grass,
    required this.slabs,
    required this.spruce,
    required this.clouds,
    required this.sprites,
  });

  final _Frame mountain;
  final _Frame fog;
  final _Frame ground;
  final List<_Frame> water;
  final List<_FallFrames> falls;
  final List<List<_Frame>> grass;
  final List<List<_Frame>> slabs;
  final _Frame? spruce;
  final List<_Frame> clouds;
  final _SpriteSheet sprites;

  int get bytes {
    int total = mountain.bytes * 4 + fog.bytes + ground.bytes;
    for (final _Frame tile in water) {
      total += tile.bytes * 3;
    }
    for (final _FallFrames fall in falls) {
      total += fall.bytes;
    }
    for (final List<_Frame> pieces in <List<_Frame>>[...grass, ...slabs]) {
      for (final _Frame piece in pieces) {
        total += piece.bytes;
      }
    }
    total += (spruce?.bytes ?? 0) + sprites.frame.bytes;
    for (final _Frame cloud in clouds) {
      total += cloud.bytes;
    }
    return total;
  }
}

class _FallPlan {
  const _FallPlan({required this.fall, required this.pool});

  final MeadowFall fall;
  final Rect pool;
}

class _GrassPiece {
  const _GrassPiece({required this.rect, required this.strokes});

  final Rect rect;
  final List<List<MeadowGrassStroke>> strokes;
}

class _GrassPlan {
  const _GrassPlan({required this.band, required this.pieces});

  final MeadowGrassBand band;
  final List<_GrassPiece> pieces;
}

class _Cluster {
  const _Cluster({required this.rect, required this.trees});

  final Rect rect;
  final List<MeadowTree> trees;
}

class _SlabPlan {
  const _SlabPlan({
    required this.sortKey,
    required this.bounds,
    required this.clusters,
  });

  final double sortKey;
  final Rect bounds;
  final List<_Cluster> clusters;
}

enum _SpriteKind { glare, glint, flow, ripple }

class _SpritePlan {
  const _SpritePlan({
    required this.kind,
    required this.ellipse,
    required this.ring,
  });

  final _SpriteKind kind;
  final MeadowEllipse ellipse;
  final bool ring;
}

class _Plan {
  factory _Plan(MeadowTerrain terrain, List<MeadowGrassBand> grass) {
    final MeadowMountains mountains = terrain.mountains;
    final MeadowWater water = terrain.water;
    final MeadowGroundDressing ground = terrain.ground;
    final double groundTop = ground.groundOutline
        .where((Offset point) => point.dy < meadowWorldHeight)
        .map((Offset point) => point.dy)
        .reduce(math.max);
    final double mountainTop = <double>[
      for (final MeadowRange range in <MeadowRange>[
        mountains.far,
        mountains.high,
        mountains.massif,
      ])
        range.ridge.map((Offset point) => point.dy).reduce(math.min),
      for (final List<Offset> outline in terrain.sky.nightClip)
        outline.map((Offset point) => point.dy).reduce(math.min),
    ].reduce(math.min);
    final Rect mountain = Rect.fromLTRB(
      0,
      math.max(0, mountainTop - _edge - 1),
      meadowWorldWidth,
      math.min(_mountainFloor + _edge, groundTop + _edge),
    );
    final List<MeadowFogBand> fogBands = mountains.fogBands;
    final Rect fog = _union(<Rect>[fogBands[0].rect, fogBands[1].rect])
        .intersect(mountain);

    final List<Offset> bands = <Offset>[
      ...water.outerLeft,
      ...water.outerRight,
    ];
    final Rect groundBounds = _union(<Rect>[
      _pointBounds(ground.groundOutline),
      _pointBounds(bands),
      _shapeBounds(ground.farShore),
      ..._boundsOf(ground.mottles),
      ..._boundsOf(ground.wetShore),
      ..._boundsOf(ground.streamEdges),
      ..._boundsOf(ground.stones),
      ..._boundsOf(ground.pebbles),
      ..._boundsOf(ground.reeds),
    ]).inflate(_bankBlur * _blurReach);
    final Rect groundRect = Rect.fromLTRB(
      0,
      math.max(0, groundBounds.top),
      meadowWorldWidth,
      meadowWorldHeight,
    );

    final double split = water.lakeNearY + _edge;
    final Rect lake = _pointBounds(water.lakeOutline).inflate(_edge);
    final List<Rect> waterTiles = <Rect>[
      _union(<Rect>[
        Rect.fromLTRB(lake.left, lake.top, lake.right, split),
        ?_streamSpan(water, lake.top, split),
      ]).intersect(_world),
      for (double top = split; top < meadowWorldHeight; top += _streamRows)
        if (_streamSpan(
              water,
              top,
              math.min(top + _streamRows, meadowWorldHeight),
            )
            case final Rect span)
          span.intersect(_world),
    ];

    final List<_FallPlan> falls = <_FallPlan>[
      for (final MeadowFall fall in mountains.falls)
        _FallPlan(fall: fall, pool: _shapesBounds(_poolShapes(fall))),
    ];

    final MeadowOldSpruce? oldSpruce = terrain.forest.oldSpruce;
    final List<MeadowStar> stars = terrain.sky.stars;
    final Rect starRect = Rect.fromLTRB(
      0,
      0,
      meadowWorldWidth,
      stars
              .map((MeadowStar star) => star.centre.dy + star.radius)
              .fold<double>(0, math.max) +
          _edge,
    );

    final List<_SpritePlan> sprites = <_SpritePlan>[
      _SpritePlan(kind: _SpriteKind.glare, ellipse: ground.glare, ring: false),
      for (final MeadowGlint glint in ground.glints)
        _SpritePlan(
          kind: _SpriteKind.glint,
          ellipse: glint.ellipse,
          ring: false,
        ),
      for (final MeadowFlowMark flow in ground.flows)
        _SpritePlan(kind: _SpriteKind.flow, ellipse: flow.ellipse, ring: false),
      for (final MeadowRipple ripple in ground.ripples)
        _SpritePlan(
          kind: _SpriteKind.ripple,
          ellipse: ripple.ellipse,
          ring: true,
        ),
    ];

    return _Plan._(
      groundTop: groundTop,
      mountain: mountain,
      fog: fog,
      ground: groundRect,
      water: List<Rect>.unmodifiable(waterTiles),
      falls: List<_FallPlan>.unmodifiable(falls),
      grass: List<_GrassPlan>.unmodifiable(grass.map(_grassPlan)),
      slabs: List<_SlabPlan>.unmodifiable(_slabPlans(terrain.forest.trees)),
      spruce: oldSpruce?.frameAtOrigin.shift(Offset(oldSpruce.x, oldSpruce.y)),
      stars: starRect,
      clouds: List<Rect>.unmodifiable(<Rect>[
        for (final MeadowCloud cloud in terrain.sky.clouds)
          _union(<Rect>[
            cloud.bounds,
            for (final MeadowEllipse puff in cloud.puffs)
              _geometryBounds(puff).inflate(1),
          ]),
      ]),
      sprites: List<_SpritePlan>.unmodifiable(sprites),
    );
  }

  const _Plan._({
    required this.groundTop,
    required this.mountain,
    required this.fog,
    required this.ground,
    required this.water,
    required this.falls,
    required this.grass,
    required this.slabs,
    required this.spruce,
    required this.stars,
    required this.clouds,
    required this.sprites,
  });

  final double groundTop;
  final Rect mountain;
  final Rect fog;
  final Rect ground;
  final List<Rect> water;
  final List<_FallPlan> falls;
  final List<_GrassPlan> grass;
  final List<_SlabPlan> slabs;
  final Rect? spruce;
  final Rect stars;
  final List<Rect> clouds;
  final List<_SpritePlan> sprites;

  _Frames frames(double density) {
    final _Frame mountainFrame = _Frame(mountain, density);
    final _Frame waterGrid = _Frame(
      Rect.fromLTRB(0, water.first.top, meadowWorldWidth, meadowWorldHeight),
      density,
    );
    return _Frames(
      mountain: mountainFrame,
      fog: _Frame.within(mountainFrame, fog),
      ground: _Frame(ground, density),
      water: <_Frame>[
        for (final Rect tile in water) _Frame.snapped(waterGrid, tile),
      ],
      falls: <_FallFrames>[
        for (final _FallPlan fall in falls)
          _FallFrames(
            body: _Frame(fall.fall.bounds, density * _fallBodySupersample),
            pool: _Frame(fall.pool, density),
            streaks: <_StreakFrame>[
              for (final MeadowStreak streak in fall.fall.streaks)
                _StreakFrame(
                  streak.shape.strokeWidth!,
                  streak.shape.dash.fold<double>(
                    0,
                    (double a, double b) => a + b,
                  ),
                  density,
                ),
            ],
          ),
      ],
      grass: <List<_Frame>>[
        for (final _GrassPlan band in grass)
          <_Frame>[
            for (final _GrassPiece piece in band.pieces)
              _Frame(piece.rect, density),
          ],
      ],
      slabs: <List<_Frame>>[
        for (final _SlabPlan slab in slabs)
          <_Frame>[
            for (final _Cluster cluster in slab.clusters)
              _Frame(cluster.rect, density),
          ],
      ],
      spruce: spruce == null ? null : _Frame(spruce!, density),
      clouds: <_Frame>[for (final Rect cloud in clouds) _Frame(cloud, density)],
      sprites: _spriteSheet(sprites, density),
    );
  }
}

Rect? _streamSpan(MeadowWater water, double top, double bottom) {
  final List<Offset> points = <Offset>[
    for (final List<Offset> edge in <List<Offset>>[
      water.edgeLeft,
      water.edgeRight,
    ])
      for (int i = 0; i + 1 < edge.length; i++)
        if (math.max(edge[i].dy, edge[i + 1].dy) >= top &&
            math.min(edge[i].dy, edge[i + 1].dy) <= bottom) ...<Offset>[
          edge[i],
          edge[i + 1],
        ],
  ];
  if (points.isEmpty) {
    return null;
  }
  final Rect bounds = _pointBounds(points).inflate(_edge);
  return Rect.fromLTRB(bounds.left, top, bounds.right, bottom);
}

typedef _Blade = ({MeadowGrassStroke stroke, double left, double right});

_Blade _blade(MeadowGrassStroke stroke, double pad) {
  final List<double> xs = <double>[
    stroke.start.dx,
    stroke.control.dx,
    stroke.end.dx,
  ];
  return (
    stroke: stroke,
    left: xs.reduce(math.min) - pad,
    right: xs.reduce(math.max) + pad,
  );
}

_GrassPlan _grassPlan(MeadowGrassBand band) {
  final double pad = band.strokeWidth / 2 + 1;
  final List<_Blade> blades = <_Blade>[
    for (final List<MeadowGrassStroke> shade in band.strokes)
      for (final MeadowGrassStroke stroke in shade) _blade(stroke, pad),
  ]..sort((_Blade a, _Blade b) => a.left.compareTo(b.left));
  final List<_GrassPiece> pieces = <_GrassPiece>[];
  int first = 0;
  while (first < blades.length) {
    double right = blades[first].right;
    int last = first + 1;
    while (last < blades.length && blades[last].left - right <= _grassGap) {
      right = math.max(right, blades[last].right);
      last++;
    }
    final Rect rect = Rect.fromLTRB(
      blades[first].left,
      band.top,
      right,
      band.top + band.height,
    ).intersect(_world);
    if (rect.width > 0 && rect.height > 0) {
      final Set<MeadowGrassStroke> members = Set<MeadowGrassStroke>.identity()
        ..addAll(
          blades.sublist(first, last).map((_Blade blade) => blade.stroke),
        );
      pieces.add(
        _GrassPiece(
          rect: rect,
          strokes: List<List<MeadowGrassStroke>>.unmodifiable(
            <List<MeadowGrassStroke>>[
              for (final List<MeadowGrassStroke> shade in band.strokes)
                List<MeadowGrassStroke>.unmodifiable(
                  shade.where(members.contains),
                ),
            ],
          ),
        ),
      );
    }
    first = last;
  }
  return _GrassPlan(band: band, pieces: List<_GrassPiece>.unmodifiable(pieces));
}

List<_SlabPlan> _slabPlans(List<MeadowTree> trees) {
  final List<_SlabPlan> slabs = <_SlabPlan>[];
  int next = 0;
  while (next < trees.length) {
    final double first = trees[next].y;
    final List<MeadowTree> group = <MeadowTree>[];
    while (next < trees.length && trees[next].y - first < _slabRows) {
      group.add(trees[next]);
      next++;
    }
    final Rect bounds = Rect.fromLTRB(
      group
          .map((MeadowTree tree) => tree.x - tree.height * _treeReach)
          .reduce(math.min),
      group
          .map((MeadowTree tree) => tree.y - tree.height - _slabSpill)
          .reduce(math.min),
      group
          .map((MeadowTree tree) => tree.x + tree.height * _treeReach)
          .reduce(math.max),
      group.map((MeadowTree tree) => tree.y + _slabSpill).reduce(math.max),
    );
    final List<MeadowTree> byX = List<MeadowTree>.of(group)
      ..sort(
        (MeadowTree a, MeadowTree b) => (a.x - a.height * _treeReach).compareTo(
          b.x - b.height * _treeReach,
        ),
      );
    final List<_Cluster> clusters = <_Cluster>[];
    int start = 0;
    while (start < byX.length) {
      double right = byX[start].x + byX[start].height * _treeReach;
      int end = start + 1;
      while (end < byX.length &&
          byX[end].x - byX[end].height * _treeReach - right <= _treeGap) {
        right = math.max(right, byX[end].x + byX[end].height * _treeReach);
        end++;
      }
      final Set<MeadowTree> members = byX.sublist(start, end).toSet();
      final List<MeadowTree> ordered = <MeadowTree>[
        for (final MeadowTree tree in group)
          if (members.contains(tree)) tree,
      ];
      final Rect art = _union(<Rect>[
        for (final MeadowTree tree in ordered) _shapesBounds(tree.art),
      ]);
      final Rect rect = Rect.fromLTRB(
        byX[start].x - byX[start].height * _treeReach,
        bounds.top,
        right,
        bounds.bottom,
      ).intersect(art).intersect(_world);
      if (rect.width > 0 && rect.height > 0) {
        clusters.add(
          _Cluster(rect: rect, trees: List<MeadowTree>.unmodifiable(ordered)),
        );
      }
      start = end;
    }
    slabs.add(
      _SlabPlan(
        sortKey: bounds.bottom - _slabKeyLift,
        bounds: bounds,
        clusters: List<_Cluster>.unmodifiable(clusters),
      ),
    );
  }
  return slabs;
}

_SpriteSheet _spriteSheet(List<_SpritePlan> sprites, double density) {
  final List<MeadowMarkSprite> placed = <MeadowMarkSprite>[];
  int x = _spritePad;
  int y = _spritePad;
  int row = 0;
  int widest = 1;
  for (final _SpritePlan sprite in sprites) {
    final double stroke = sprite.ring ? _rippleStroke : 0;
    final int width =
        ((sprite.ellipse.radiusX * 2 + stroke) * density).ceil() + 2;
    final int height =
        ((sprite.ellipse.radiusY * 2 + stroke) * density).ceil() + 2;
    if (x + width + _spritePad > _spriteSheetWidth && x > _spritePad) {
      x = _spritePad;
      y += row + _spritePad;
      row = 0;
    }
    placed.add(
      MeadowMarkSprite(
        source: Rect.fromLTWH(
          x.toDouble(),
          y.toDouble(),
          width.toDouble(),
          height.toDouble(),
        ),
        anchor: Offset(x + width / 2, y + height / 2),
      ),
    );
    x += width + _spritePad;
    row = math.max(row, height);
    widest = math.max(widest, x);
  }
  return _SpriteSheet(
    frame: _Frame._(Offset.zero, density, widest, y + row + _spritePad),
    sprites: List<MeadowMarkSprite>.unmodifiable(placed),
  );
}
