import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/palette.dart';
import 'package:field_notes/design/tokens/shapes.dart';
import 'package:field_notes/design/tokens/theme_context.dart';
import 'package:field_notes/design/tokens/typography.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_kept_background.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/model/garden_motion.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_motion.dart';
import 'package:field_notes/features/garden/scene/meadow_ambience.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_pacer.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_scene_cache.dart';
import 'package:field_notes/features/garden/scene/meadow_scene_density.dart';
import 'package:field_notes/features/garden/scene/meadow_stage_tooltip.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart'
    hide MeadowRange;
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:field_notes/features/garden/season/season_player.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';

const String meadowLoadingMessage = 'Growing your meadow…';
const Color meadowTextScrim = Color.fromRGBO(28, 22, 16, 0.72);
const Color meadowTextInk = Palette.mediaInk;
const BorderRadius meadowTextScrimRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusMd),
);
const EdgeInsets _loadingPadding = EdgeInsets.symmetric(
  horizontal: 14,
  vertical: 8,
);
const String meadowStageHint = 'Drag to look around · tap a flower';
const String meadowFlowerTapLabel = "Show a flower's day";

const Duration meadowFocusPanDuration = Duration(milliseconds: 600);
const Cubic meadowFocusPanCurve = Cubic(0.33, 0, 0.2, 1);

const Duration _fadeIn = Duration(milliseconds: 300);
const Duration _sharpenIn = Duration(milliseconds: 300);
const Duration _behindWait = Duration(milliseconds: 1);
const double meadowStageDefaultLatitude = 40;
const int _frameFreeShare = 8;
const double _dragSlop = 5;
const double _headReach = 5;
const double _headSpread = 24;
const double _tipLift = 14;
const double _spotDrop = 14;
const double _spruceSlack = 6;
const double _spruceTipRow = 0.15;
const double _tipInset = 8;
const double _fullTipBottom = 54;
const double _hintTop = 8;
const double _fullHintBottom = 18;
const double _settleSeconds = 6;
const double _settleStep = 1 / 20;
const double _revealWindow = meadowRevealSeconds;
const Color _hintFill = Color.fromRGBO(30, 24, 18, 0.5);
const BorderRadius _hintRadius = BorderRadius.all(Radius.circular(20));
const Color _hintInk = Color(0xFFFFFFFF);
const Color _glassTipFill = Color.fromRGBO(28, 22, 16, 0.5);
const Color _glassTipEdge = Color.fromRGBO(255, 250, 240, 0.24);
const Color _glassTipHighlight = Color.fromRGBO(255, 255, 255, 0.14);
const Color _glassTipInk = Color.fromRGBO(251, 243, 228, 1);
const Color _glassTipSubInk = Color.fromRGBO(251, 243, 228, 0.8);
const SharedBackdropLook meadowGlassTipLook = SharedBackdropLook(sigma: 16);
const double _glassTipInset = 12;
const BorderRadius _glassTipRadius = BorderRadius.all(Radius.circular(14));
const List<BoxShadow> _glassTipShadows = <BoxShadow>[
  BoxShadow(
    color: Color.fromRGBO(0, 0, 0, 0.6),
    offset: Offset(0, 12),
    blurRadius: 28,
    spreadRadius: -12,
  ),
];

String meadowStageLabel(MeadowYear year) {
  final String counts = meadowCountPhrase(year.blooms, year.sprouts);
  final String growing = year.limit < year.daysInYear ? ' so far' : '';
  return 'Meadow, ${year.year}: $counts$growing';
}

class MeadowStage extends StatefulWidget {
  const MeadowStage({
    super.key,
    required this.year,
    required this.seed,
    required this.sky,
    required this.morning,
    required this.mode,
    required this.compact,
    this.growthPoint,
    this.growAnimated = false,
    this.highlight,
    this.motion,
    this.readyOverlay,
    this.semanticLabel,
    this.onDragged,
    this.onDragEnd,
    this.cover,
    this.glassTips = false,
    this.overlayBottom,
    this.panTo,
    this.pausesWhenInactive = true,
    this.seasonPick = SeasonPick.followsYear,
    this.latitude = meadowStageDefaultLatitude,
  });

  final MeadowYear year;
  final int seed;
  final SkyScene sky;
  final bool morning;
  final MeadowSceneMode mode;
  final bool compact;
  final int? growthPoint;
  final bool growAnimated;
  final MeadowRange? highlight;
  final GardenMotionProfile? motion;
  final Widget? readyOverlay;
  final String? semanticLabel;
  final VoidCallback? onDragged;
  final VoidCallback? onDragEnd;
  final bool? cover;
  final bool glassTips;
  final double? overlayBottom;
  final MeadowRange? panTo;
  final bool pausesWhenInactive;
  final SeasonPick seasonPick;
  final double latitude;

  int get resolvedGrowthPoint => growthPoint ?? year.limit;

  DateTime get shownDay =>
      DateTime.utc(year.year, 1, 1 + math.max(0, resolvedGrowthPoint - 1));

  SeasonMoment get shownSeason =>
      seasonShown(pick: seasonPick, day: shownDay, latitude: latitude);

  bool get covers => cover ?? (compact || mode == MeadowSceneMode.full);

  @override
  State<MeadowStage> createState() => MeadowStageState();
}

class MeadowStageState extends State<MeadowStage>
    with TickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: _fadeIn,
  );
  late final AnimationController _panMotion;
  late final AnimationController _sharpen;
  late final AppLifecycleListener _lifecycle;
  late final SeasonPlayer _seasons;
  late SeasonMoment _season;
  late SeasonMoment _seasonTarget;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  int _generation = 0;
  _Geometry? _geometry;
  _SceneImages? _scene;
  _SceneImages? _leaving;
  _Build? _build;
  int _buildSteps = 0;
  int _buildFrames = 0;
  int _opening = 0;
  int _openingBatches = 0;
  int _openingWaited = 0;
  Duration _openingGpu = Duration.zero;
  Duration _openingLargestBatch = Duration.zero;
  int? _stepCallback;
  Timer? _stepTimer;
  bool _covered = false;
  Size? _box;
  double _ratio = 1;
  TargetPlatform? _platform;
  late MeadowPalette _palette;
  GardenMotionProfile _motion = GardenMotionProfile.reduced;
  AppLifecycleState? _lifecycleState;
  bool _awake = true;
  MeadowAmbience? _ambience;
  List<MeadowPlant> _targets = const <MeadowPlant>[];
  double _time = 0;
  Duration _lastElapsed = Duration.zero;
  Map<int, double> _reveals = const <int, double>{};
  MeadowRange? _previousHighlight;
  double _highlightSince = double.negativeInfinity;
  double? _pan;
  MeadowViewport? _viewport;
  double _dragFrom = 0;
  double _dragTravel = 0;
  bool _dragging = false;
  bool _overFlower = false;
  double? _pressX;
  double _pressTravel = 0;
  _Hit? _hit;
  bool _hintDismissed = false;
  MeadowRange? _pendingPan;
  double _panFrom = 0;
  double _panTarget = 0;
  MeadowPrograms? _programs;
  MeadowFrame? _lastFrame;
  SharedBackdropState? _backdrop;
  late final MeadowScreen _screen = MeadowScreen(_place);

  @visibleForTesting
  int get debugImageBytes =>
      (_scene?.imageBytes ?? 0) +
      (_leaving?.imageBytes ?? 0) +
      (_build?.imageBytes ?? 0);

  @visibleForTesting
  bool get debugIsReady => _scene != null;

  @visibleForTesting
  int get debugBuildSteps => _buildSteps;

  @visibleForTesting
  int get debugBuildFrames => _buildFrames;

  @visibleForTesting
  bool get debugIsRecolouring => false;

  @visibleForTesting
  MeadowEngine? get debugEngine => _scene?.engine;

  @visibleForTesting
  MeadowFrame? get debugFrame => _lastFrame;

  SeasonMoment get season => _season;

  @visibleForTesting
  int get debugOpeningBatches => _openingBatches;

  @visibleForTesting
  int get debugOpeningWaited => _openingWaited;

  @visibleForTesting
  Duration get debugOpeningGpu => _openingGpu;

  @visibleForTesting
  Duration get debugOpeningLargestBatch => _openingLargestBatch;

  @visibleForTesting
  bool get debugIsTicking => _ticker.isTicking;

  @visibleForTesting
  double? get debugSceneDensity => _scene?.key.density;

  @visibleForTesting
  MeadowViewport? get debugViewport => _viewport;

  @visibleForTesting
  double get debugTime => _time;

  @visibleForTesting
  int get debugGenerations => _generation;

  @visibleForTesting
  bool get debugIsPanning => _panMotion.isAnimating;

  bool get _animate => _motion == GardenMotionProfile.full;

  @override
  void initState() {
    super.initState();
    _palette = _paletteOf(widget);
    _season = widget.shownSeason;
    _seasonTarget = _season;
    _seasons = SeasonPlayer(
      vsync: this,
      onMoment: _seasonMoved,
      start: _season,
    );
    _lifecycleState = WidgetsBinding.instance.lifecycleState;
    _awake = _isAwake(_lifecycleState, widget.pausesWhenInactive);
    _lifecycle = AppLifecycleListener(onStateChange: _lifecycleChanged);
    _pendingPan = widget.panTo;
    _panMotion = AnimationController(
      vsync: this,
      duration: meadowFocusPanDuration,
    )..addListener(_panStep);
    _sharpen = AnimationController(vsync: this, duration: _sharpenIn)
      ..addStatusListener(_sharpened);
    _generate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final TargetPlatform platform = Theme.of(context).platform;
    if (ratio != _ratio || platform != _platform) {
      _ratio = ratio;
      _platform = platform;
      _scheduleStep();
    }
    _syncCover();
    _syncMotion();
    if (_reducesMotion && _seasons.isTurning) {
      _seasons.show(_seasonTarget, reduceMotion: true);
    }
    final SharedBackdropState? backdrop = SharedBackdrop.findOf(context);
    if (!identical(backdrop, _backdrop)) {
      _backdrop = backdrop;
      _shadeGlass();
    }
  }

  bool get _reducesMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didUpdateWidget(MeadowStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool seedChanged = oldWidget.seed != widget.seed;
    if (seedChanged ||
        (!identical(oldWidget.year, widget.year) &&
            !listEquals(oldWidget.year.days, widget.year.days))) {
      _regenerate(dropScene: seedChanged);
    }
    if (oldWidget.mode != widget.mode || oldWidget.compact != widget.compact) {
      _scheduleStep();
    }
    _syncPalette();
    _syncGrowth(oldWidget.resolvedGrowthPoint);
    _syncSeason(oldWidget);
    if (oldWidget.highlight != widget.highlight) {
      _previousHighlight = oldWidget.highlight;
      _highlightSince = _time;
    }
    if (oldWidget.compact != widget.compact) {
      _hit = null;
    }
    final MeadowRange? panTo = widget.panTo;
    if (panTo != oldWidget.panTo) {
      _pendingPan = panTo;
      if (panTo != null) {
        _hit = null;
        _schedulePan();
      }
    }
    if (oldWidget.pausesWhenInactive != widget.pausesWhenInactive) {
      _syncAwake();
    }
    _syncMotion();
  }

  @override
  void dispose() {
    _generation++;
    final int? callback = _stepCallback;
    if (callback != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(callback);
    }
    _stepTimer?.cancel();
    _stepTimer = null;
    _pacer.leave(this);
    _lifecycle.dispose();
    _seasons.dispose();
    _ticker.dispose();
    _panMotion.dispose();
    _sharpen.dispose();
    _fade.dispose();
    _frame.dispose();
    _build?.dispose();
    _releaseGeometry();
    final _SceneImages? leaving = _leaving;
    if (leaving != null) {
      _drop(leaving);
    }
    final _SceneImages? scene = _scene;
    if (scene != null) {
      _drop(scene);
    }
    super.dispose();
  }

  void _loadPrograms() {
    if (_programs != null) {
      return;
    }
    final MeadowPrograms? loaded = MeadowPrograms.loaded;
    if (loaded != null) {
      _programs = loaded;
      return;
    }
    final int generation = _generation;
    MeadowPrograms.load().then(
      (MeadowPrograms programs) {
        if (!mounted || generation != _generation) {
          return;
        }
        _programs = programs;
        _scheduleStep();
      },
      onError: (Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'meadow stage',
            context: ErrorDescription('while loading the meadow shaders'),
          ),
        );
      },
    );
  }

  void _generate() {
    final int generation = ++_generation;
    _loadPrograms();
    final MeadowYear year = widget.year;
    final int seed = widget.seed;
    final MeadowSceneKey key = MeadowSceneKey(seed: seed, year: year);
    final _Geometry? shared = _geometries.acquire(key);
    if (shared != null) {
      _geometry = shared;
      _scheduleStep();
      return;
    }
    _generateGeometry(seed, year).then(
      (_Parts parts) {
        if (!mounted || generation != _generation) {
          return;
        }
        _geometry = _geometries.share(
          key,
          _Geometry(
            seed: seed,
            year: year,
            terrain: parts.terrain,
            plants: parts.plants,
            grass: parts.grass,
          ),
        );
        _scheduleStep();
      },
      onError: (Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'meadow stage',
            context: ErrorDescription('while generating the meadow'),
          ),
        );
      },
    );
  }

  void _regenerate({required bool dropScene}) {
    _build?.dispose();
    _build = null;
    _releaseGeometry();
    if (dropScene) {
      final _SceneImages? leaving = _leaving;
      if (leaving != null) {
        _drop(leaving);
      }
      final _SceneImages? scene = _scene;
      if (scene != null) {
        _drop(scene);
      }
      _leaving = null;
      _scene = null;
      _ambience = null;
      _targets = const <MeadowPlant>[];
      _reveals = const <int, double>{};
      _hit = null;
      _pan = null;
      _viewport = null;
      _fade.value = 0;
      _syncTicker();
    }
    _generate();
  }

  void _releaseGeometry() {
    final _Geometry? geometry = _geometry;
    if (geometry != null) {
      _geometries.release(geometry.cacheKey, geometry);
    }
    _geometry = null;
  }

  void _scheduleStep() {
    if (_stepCallback != null || _stepTimer != null) {
      return;
    }
    if (_buildsWithoutFrames) {
      _stepTimer = Timer(
        _pacer.isBehind ? _behindWait : Duration.zero,
        _timerFired,
      );
      return;
    }
    _scheduleFrameStep();
  }

  void _scheduleFrameStep() {
    _stepCallback = SchedulerBinding.instance.scheduleFrameCallback(_step);
  }

  bool get _buildsWithoutFrames =>
      _scene == null &&
      !_covered &&
      _awake &&
      !SchedulerBinding.instance.hasScheduledFrame;

  void _timerFired() {
    _stepTimer = null;
    if (!mounted) {
      return;
    }
    if (!_buildsWithoutFrames) {
      _scheduleFrameStep();
      return;
    }
    _run(onFrame: false);
  }

  void _step(Duration timeStamp) {
    _stepCallback = null;
    if (!mounted) {
      return;
    }
    _run(onFrame: true);
  }

  void _run({required bool onFrame}) {
    final Duration frame = _frameInterval;
    final _ImageKey? wanted = _wanted();
    if (wanted != null && _leaving == null && _scene?.key != wanted) {
      final _SceneImages? shared = _scenes.acquire(wanted);
      if (shared != null) {
        _build?.dispose();
        _build = null;
        _show(shared);
        if (_hasWork) {
          _scheduleStep();
        }
        return;
      }
      if (_build == null) {
        _build = _Build(wanted);
        _buildSteps = 0;
        _buildFrames = 0;
        _opening++;
        _openingBatches = 0;
        _openingWaited = 0;
        _openingGpu = Duration.zero;
        _openingLargestBatch = Duration.zero;
        _scheduleStep();
        return;
      }
    }
    final _Build? running = _build;
    if (running == null) {
      return;
    }
    if (_covered) {
      _pacer.waitTurn(this, _takeTurn);
      _scheduleStep();
      return;
    }
    final MeadowPacer pacer = _pacer;
    final bool waits = onFrame
        ? pacer.snapshotRoom == 0 || pacer.isBehind || !pacer.takeFrame()
        : pacer.isBehind;
    if (waits) {
      _openingWaited++;
      _scheduleStep();
      return;
    }
    _sendBuild(running, frame, onFrame: onFrame);
  }

  Duration get _frameInterval => MeadowPacer.frameInterval(
    View.maybeOf(context)?.display.refreshRate ?? 0,
  );

  bool get _wantsBuild {
    final _ImageKey? wanted = _wanted();
    return wanted != null && _leaving == null && _scene?.key != wanted;
  }

  bool get _hasWork => _build != null;

  void _sendBuild(_Build running, Duration frame, {required bool onFrame}) {
    final MeadowPacer pacer = _pacer;
    final MeadowWork kind = running.nextWork;
    final int? allowed = onFrame
        ? null
        : pacer.allowance(kind, share: frame * _frameFreeShare);
    final int started = pacer.nowMicros();
    final MeadowBatch batch = pacer.begin(kind, frame: frame);
    final int opening = _opening;
    _openingBatches++;
    _buildFrames++;
    int advances = 0;
    int steps = 0;
    _Advance advanced = _Advance.step;
    try {
      do {
        _buildSteps++;
        advances++;
        advanced = running.advance();
        if (advanced != _Advance.created) {
          steps++;
        }
      } while (advanced != _Advance.finished &&
          (allowed == null
              ? pacer.snapshotRoom > 0 && steps < MeadowPacer.snapshotsPerGap
              : steps < allowed) &&
          running.nextWork == kind &&
          MeadowPacer.keepBuilding(
            spent: Duration(microseconds: pacer.nowMicros() - started),
            advanced: advances,
            frame: frame,
          ));
    } finally {
      pacer.end(
        batch,
        steps: steps,
        answered: (Duration? cost) => _openingAnswered(opening, cost),
      );
    }
    if (advanced != _Advance.finished) {
      _scheduleStep();
      return;
    }
    _build = null;
    final _SceneImages next = _scenes.share(running.key, running.finish());
    _show(next);
    if (_wantsBuild) {
      _scheduleStep();
    }
  }

  void _openingAnswered(int opening, Duration? cost) {
    if (!mounted || opening != _opening || cost == null) {
      return;
    }
    if (cost <= Duration.zero) {
      return;
    }
    _openingGpu += cost;
    if (cost > _openingLargestBatch) {
      _openingLargestBatch = cost;
    }
  }

  bool _takeTurn() {
    if (!mounted) {
      return false;
    }
    final Duration frame = _frameInterval;
    final _Build? running = _build;
    bool sent = false;
    if (running != null && _pacer.snapshotRoom > 0) {
      _sendBuild(running, frame, onFrame: true);
      sent = true;
    }
    if (sent || _hasWork || _wantsBuild) {
      _scheduleStep();
    }
    return sent;
  }

  void _syncCover() {
    final bool covered = ModalRoute.of(context)?.isCurrent == false;
    if (covered == _covered) {
      return;
    }
    _covered = covered;
    if (covered) {
      return;
    }
    if (_hasWork) {
      _scheduleStep();
    }
  }

  _ImageKey? _wanted() {
    final _Geometry? geometry = _geometry;
    final Size? box = _box;
    final TargetPlatform? platform = _platform;
    final MeadowPrograms? programs = _programs;
    if (geometry == null ||
        box == null ||
        platform == null ||
        programs == null) {
      return null;
    }
    return _ImageKey(
      geometry: geometry,
      programs: programs,
      density: meadowSceneDensity(
        box: box,
        devicePixelRatio: _ratio,
        cover: widget.covers,
        platform: platform,
      ),
    );
  }

  void _show(_SceneImages next) {
    final _SceneImages? previous = _scene;
    final _SceneImages? leaving = _leaving;
    final bool sameGeometry =
        previous != null && identical(previous.key.geometry, next.key.geometry);
    final bool crossfade = sameGeometry && !_ticker.muted;
    setState(() {
      _scene = next;
      _leaving = crossfade ? previous : null;
      if (!sameGeometry) {
        final _Geometry geometry = next.key.geometry;
        _ambience = MeadowAmbience(
          seed: geometry.seed,
          terrain: geometry.terrain,
          plants: geometry.plants,
          year: geometry.year,
        );
        _hit = null;
        _syncTargets();
        if (!_animate) {
          _settleAmbience();
        }
      }
    });
    if (leaving != null) {
      _drop(leaving);
    }
    if (!crossfade && previous != null) {
      _drop(previous);
    }
    if (previous == null) {
      _fade.forward(from: 0);
    }
    if (crossfade) {
      _sharpen.forward(from: 0);
    }
    _syncTicker();
  }

  void _sharpened(AnimationStatus status) {
    final _SceneImages? leaving = _leaving;
    if (status != AnimationStatus.completed || leaving == null) {
      return;
    }
    setState(() {
      _leaving = null;
    });
    _drop(leaving);
    if (_wantsBuild) {
      _scheduleStep();
    }
  }

  bool get _rolls => switch (_platform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };

  MeadowPlacement? _place() {
    final RenderObject? box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) {
      return null;
    }
    final List<double> at = box.getTransformTo(null).storage;
    final double scale = at[0];
    final bool upright =
        scale > 0 && at[5] == scale && at[1] == 0 && at[4] == 0;
    return upright
        ? (
            ratio: scale * _ratio,
            origin: Offset(at[12], at[13]) * _ratio,
            rolls: _rolls,
          )
        : null;
  }

  void _drop(_SceneImages scene) {
    scene.engine.release(_screen);
    _scenes.release(scene.key, scene);
  }

  void _settleAmbience() {
    final MeadowAmbience? ambience = _ambience;
    if (ambience == null) {
      return;
    }
    for (double t = 0; t < _settleSeconds; t += _settleStep) {
      ambience.step(
        _settleStep,
        targets: _targets,
        dayLife: _palette.dayLife,
        fireflies: _palette.fireflies,
      );
    }
  }

  void _syncPalette() {
    final MeadowPalette next = _paletteOf(widget);
    if (next == _palette) {
      return;
    }
    _palette = next;
    if (!_animate) {
      _ambience?.step(
        0,
        targets: _targets,
        dayLife: next.dayLife,
        fireflies: next.fireflies,
      );
    }
  }

  void _syncGrowth(int before) {
    final int after = widget.resolvedGrowthPoint;
    if (after == before) {
      return;
    }
    if (_scene != null) {
      _reveals = Map<int, double>.unmodifiable(<int, double>{
        for (final MapEntry<int, double> reveal in _reveals.entries)
          if (reveal.key < after && _time - reveal.value < _revealWindow)
            reveal.key: reveal.value,
        for (int day = before; day < after; day++) day: _time,
      });
    }
    final _Hit? hit = _hit;
    if (hit != null && !hit.visibleAt(after)) {
      _hit = null;
    }
    _syncTargets();
  }

  void _syncSeason(MeadowStage oldWidget) {
    final SeasonMoment target = widget.shownSeason;
    final bool picked = oldWidget.seasonPick != widget.seasonPick;
    if (!picked && target == _seasonTarget) {
      return;
    }
    _seasonTarget = target;
    _seasons.show(
      target,
      reduceMotion: _reducesMotion || (!picked && !_seasons.isTurning),
    );
  }

  void _seasonMoved(SeasonMoment moment) {
    if (moment == _season) {
      return;
    }
    _season = moment;
    _frame.value++;
    _shadeGlass();
  }

  void _shadeGlass() => _backdrop?.shadeScene(seasonGlassShade(_season));

  void _syncTargets() {
    final _Geometry? geometry = _scene?.key.geometry;
    if (geometry == null) {
      _targets = const <MeadowPlant>[];
      return;
    }
    final int growthPoint = widget.resolvedGrowthPoint;
    _targets = List<MeadowPlant>.unmodifiable(<MeadowPlant>[
      for (final MeadowPlant plant in geometry.plants.plants)
        if (!plant.hidden && plant.mood != null && plant.dayIndex < growthPoint)
          plant,
    ]);
  }

  void _syncMotion() {
    _motion =
        widget.motion ??
        resolveGardenMotion(
          reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
          bloomCount: widget.year.blooms + widget.year.sprouts,
        );
    _syncTicker();
  }

  void _syncTicker() {
    final bool run = _animate && _scene != null && _awake;
    if (run && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _lifecycleChanged(AppLifecycleState state) {
    _lifecycleState = state;
    _syncAwake();
  }

  void _syncAwake() {
    final bool awake = _isAwake(_lifecycleState, widget.pausesWhenInactive);
    if (awake == _awake) {
      return;
    }
    _awake = awake;
    _syncTicker();
  }

  void _tick(Duration elapsed) {
    final double seconds =
        (elapsed - _lastElapsed).inMicroseconds /
        Duration.microsecondsPerSecond;
    _lastElapsed = elapsed;
    if (seconds <= 0) {
      return;
    }
    _time += seconds;
    _ambience?.step(
      seconds,
      targets: _targets,
      dayLife: _palette.dayLife,
      fireflies: _palette.fireflies,
    );
    _frame.value++;
  }

  void _resize(Size box) {
    if (box == _box) {
      return;
    }
    _box = box;
    _scheduleStep();
  }

  MeadowViewport _viewportOf(Size box, _Geometry geometry) {
    final MeadowViewport viewport = MeadowViewport.resolve(
      box: box,
      cover: widget.covers,
      pan: _pan,
      focusX: geometry.terrain.sky.focusX,
    );
    _viewport = viewport;
    return viewport;
  }

  void _point({required bool overFlower, required _Hit? hit}) {
    if (overFlower == _overFlower && hit == _hit) {
      return;
    }
    setState(() {
      _overFlower = overFlower;
      _hit = hit;
    });
  }

  _Hit? _hitAt(Offset local) {
    final _SceneImages? scene = _scene;
    final MeadowViewport? viewport = _viewport;
    if (scene == null || viewport == null) {
      return null;
    }
    return _hitTest(
      viewport.toWorld(local),
      geometry: scene.key.geometry,
      growthPoint: widget.resolvedGrowthPoint,
    );
  }

  void _hover(PointerHoverEvent event) {
    if (_dragging) {
      return;
    }
    final _Hit? hit = _hitAt(event.localPosition);
    _point(overFlower: hit != null, hit: widget.compact ? _hit : hit);
  }

  void _exit(PointerExitEvent event) {
    _point(overFlower: false, hit: widget.compact ? _hit : null);
  }

  void _pressed(PointerDownEvent event) {
    _pressX = event.localPosition.dx;
    _pressTravel = 0;
  }

  void _moved(PointerMoveEvent event) {
    final double? from = _pressX;
    if (from == null) {
      return;
    }
    _pressTravel = math.max(
      _pressTravel,
      (event.localPosition.dx - from).abs(),
    );
  }

  void _tapped(Offset localPosition) {
    if (!widget.compact || _pressTravel > _dragSlop) {
      return;
    }
    setState(() {
      _hintDismissed = true;
      _hit = _hitAt(localPosition);
    });
  }

  void _schedulePan() {
    if (_pendingPan == null) {
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        _startPan();
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _startPan() {
    final MeadowRange? range = _pendingPan;
    final _SceneImages? scene = _scene;
    final Size? box = _box;
    if (range == null || scene == null || box == null || !widget.covers) {
      return;
    }
    _pendingPan = null;
    final _Geometry geometry = scene.key.geometry;
    final double target = _panTargetFor(range, geometry, box);
    final double from = _viewport?.pan ?? _pan ?? target;
    final bool still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still || (target - from).abs() < 0.5) {
      _panMotion.stop();
      setState(() => _pan = target);
      return;
    }
    _panFrom = from;
    _panTarget = target;
    _panMotion.forward(from: 0);
  }

  double _panTargetFor(MeadowRange range, _Geometry geometry, Size box) {
    final MeadowViewport cover = MeadowViewport.resolve(
      box: box,
      cover: true,
      focusX: geometry.terrain.sky.focusX,
    );
    final double visible = box.width / cover.scale;
    final int growthPoint = widget.resolvedGrowthPoint;
    final List<double> xs = <double>[
      for (final MeadowPlant plant in geometry.plants.plants)
        if (plant.dayIndex >= range.first &&
            plant.dayIndex <= range.last &&
            plant.dayIndex < growthPoint)
          plant.x,
    ];
    final double centre = xs.isEmpty
        ? (range.first + range.last) /
              2 /
              geometry.year.daysInYear *
              meadowWorldWidth
        : xs.reduce((double a, double b) => a + b) / xs.length;
    return (centre - visible / 2).clamp(
      0.0,
      math.max(0.0, meadowWorldWidth - visible),
    );
  }

  void _panStep() {
    final double t = meadowFocusPanCurve.transform(_panMotion.value);
    final double pan = _panFrom + (_panTarget - _panFrom) * t;
    if (pan != _pan) {
      setState(() => _pan = pan);
    }
  }

  void _dragStarted(DragStartDetails details) {
    if (_panMotion.isAnimating) {
      _panMotion.stop();
    }
    _dragFrom = _viewport?.pan ?? 0;
    _dragTravel = 0;
  }

  void _dragged(DragUpdateDetails details) {
    final MeadowViewport? viewport = _viewport;
    final _SceneImages? scene = _scene;
    final Size? box = _box;
    if (viewport == null || scene == null || box == null) {
      return;
    }
    _dragTravel += details.delta.dx;
    if (!_dragging && _dragTravel.abs() <= _dragSlop) {
      return;
    }
    final bool starting = !_dragging;
    _dragging = true;
    if (starting) {
      widget.onDragged?.call();
    }
    final double pan = MeadowViewport.resolve(
      box: box,
      cover: widget.covers,
      pan: _dragFrom - _dragTravel / viewport.scale,
      focusX: scene.key.geometry.terrain.sky.focusX,
    ).pan;
    if (starting || pan != _pan) {
      setState(() {
        _pan = pan;
        _hit = null;
        _overFlower = false;
        _hintDismissed = true;
      });
    }
  }

  void _dragFinished(DragEndDetails details) {
    _dragEnded();
  }

  void _dragEnded() {
    final bool was = _dragging;
    _dragging = false;
    if (was) {
      widget.onDragEnd?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget? overlay = widget.readyOverlay;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Semantics(
          container: true,
          image: true,
          label: widget.semanticLabel ?? meadowStageLabel(widget.year),
          excludeSemantics: true,
          child: LayoutBuilder(builder: _layout),
        ),
        if (overlay != null && _scene != null)
          FadeTransition(opacity: _fade, child: overlay),
      ],
    );
  }

  Widget _layout(BuildContext context, BoxConstraints constraints) {
    final Size box = constraints.biggest;
    if (!box.isFinite || box.isEmpty) {
      return const SizedBox.shrink();
    }
    _resize(box);
    final _SceneImages? scene = _scene;
    if (scene == null) {
      return Center(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: meadowTextScrim,
            borderRadius: meadowTextScrimRadius,
          ),
          child: Padding(
            padding: _loadingPadding,
            child: Text(
              meadowLoadingMessage,
              textAlign: TextAlign.center,
              style: context.textStyles.captionSans.copyWith(
                color: meadowTextInk,
              ),
            ),
          ),
        ),
      );
    }
    final _Geometry geometry = scene.key.geometry;
    if (_pendingPan != null) {
      _schedulePan();
    }
    final MeadowViewport viewport = _viewportOf(box, geometry);
    final _Hit? hit = _hit;
    final _SceneImages? leaving = _leaving;
    final bool full = widget.mode == MeadowSceneMode.full;
    final double? lift = widget.overlayBottom;
    final Widget painted = MouseRegion(
      cursor: _overFlower
          ? SystemMouseCursors.click
          : widget.compact
          ? SystemMouseCursors.basic
          : MouseCursor.defer,
      child: FadeTransition(
        opacity: _fade,
        child: SharedBackdropSource(
          child: ListenableBuilder(
            listenable: _frame,
            builder: (BuildContext context, Widget? child) {
              final Widget shown = CustomPaint(
                size: box,
                painter: _painter(scene, viewport, hit),
              );
              if (leaving == null) {
                return shown;
              }
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  CustomPaint(
                    size: box,
                    painter: _painter(leaving, viewport, hit),
                  ),
                  FadeTransition(opacity: _sharpen, child: shown),
                ],
              );
            },
          ),
        ),
      ),
    );
    return MouseRegion(
      onHover: _hover,
      onExit: _exit,
      child: Listener(
        onPointerDown: _pressed,
        onPointerMove: _moved,
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: _gestures(context),
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (widget.compact)
                  ExcludeFocus(
                    child: Pressable(
                      label: meadowFlowerTapLabel,
                      onPressedAt: _tapped,
                      paintsHover: false,
                      child: painted,
                    ),
                  )
                else
                  painted,
                if (hit != null) _tooltip(hit, geometry, viewport, full),
                if (widget.compact && !_hintDismissed)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: lift != null || full ? null : _hintTop,
                    bottom: lift ?? (full ? _fullHintBottom : null),
                    child: IgnorePointer(
                      child: Center(
                        child: MeadowHintPill(
                          text: meadowStageHint,
                          fontSize: widget.glassTips ? 11 : 10,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Map<Type, GestureRecognizerFactory> _gestures(BuildContext context) {
    final DeviceGestureSettings? settings = MediaQuery.maybeGestureSettingsOf(
      context,
    );
    return <Type, GestureRecognizerFactory>{
      if (widget.covers)
        HorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              HorizontalDragGestureRecognizer
            >(() => HorizontalDragGestureRecognizer(debugOwner: this), (
              HorizontalDragGestureRecognizer recognizer,
            ) {
              recognizer
                ..dragStartBehavior = DragStartBehavior.down
                ..onStart = _dragStarted
                ..onUpdate = _dragged
                ..onEnd = _dragFinished
                ..onCancel = _dragEnded
                ..gestureSettings = settings;
            }),
    };
  }

  _EnginePainter _painter(
    _SceneImages scene,
    MeadowViewport viewport,
    _Hit? hit,
  ) {
    final _Geometry geometry = scene.key.geometry;
    final MeadowAmbience? ambience = _ambience;
    final int growthPoint = widget.resolvedGrowthPoint;
    final SeasonMoment season = _season;
    final SeasonLife life = seasonLife(season, night: _palette.fireflies > 0);
    final MeadowFrame frame = MeadowFrame(
      palette: _palette,
      viewport: viewport,
      time: _time,
      animate: _animate,
      growthPoint: growthPoint,
      mode: widget.mode,
      heaviest: geometry.year.heaviest,
      bees: meadowCreatureShare(
        ambience?.bees ?? const <MeadowFlyerPose>[],
        life.bees,
      ),
      butterflies: meadowCreatureShare(
        ambience?.butterflies ?? const <MeadowFlyerPose>[],
        life.butterflies,
      ),
      fireflies: meadowCreatureShare(
        ambience?.fireflies ?? const <MeadowFireflyPose>[],
        life.fireflies,
      ),
      season: season,
      growAnimated: widget.growAnimated,
      reveals: _reveals,
      highlight: widget.highlight,
      previousHighlight: _previousHighlight,
      highlightSince: _highlightSince,
      spot: hit == null ? null : hit.anchor + const Offset(0, _spotDrop),
      caption: meadowStageCaption(
        year: widget.year.year,
        growthPoint: growthPoint,
        daysInYear: widget.year.daysInYear,
        mode: widget.mode,
      ),
    );
    if (identical(scene, _scene)) {
      _lastFrame = frame;
    }
    return _EnginePainter(engine: scene.engine, frame: frame, screen: _screen);
  }

  Widget _tooltip(
    _Hit hit,
    _Geometry geometry,
    MeadowViewport viewport,
    bool full,
  ) {
    final MeadowTip tip = hit.tip(geometry.year);
    final bool glass = widget.glassTips;
    if (widget.compact) {
      final double inset = glass ? _glassTipInset : _tipInset;
      return Positioned(
        left: inset,
        right: inset,
        bottom: widget.overlayBottom ?? (full ? _fullTipBottom : _tipInset),
        child: IgnorePointer(
          child: glass
              ? MeadowGlassTip(tip: tip, compact: true)
              : MeadowStageTooltip(tip: tip, compact: true),
        ),
      );
    }
    final Offset at = viewport.toLocal(hit.anchor);
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: IgnorePointer(
        child: FractionalTranslation(
          translation: const Offset(-0.5, -1),
          child: glass
              ? MeadowGlassTip(tip: tip, compact: false)
              : MeadowStageTooltip(tip: tip, compact: false),
        ),
      ),
    );
  }
}

class MeadowHintPill extends StatelessWidget {
  const MeadowHintPill({super.key, required this.text, this.fontSize = 10});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _hintFill,
        borderRadius: _hintRadius,
      ),
      child: SceneShade(
        color: _hintFill.withValues(alpha: 1),
        borderRadius: _hintRadius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontFamily: TypographyTokens.sans,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: _hintInk,
            ),
          ),
        ),
      ),
    );
  }
}

class MeadowGlassTip extends StatelessWidget {
  const MeadowGlassTip({super.key, required this.tip, required this.compact});

  final MeadowTip tip;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Border edge = Border.all(color: _glassTipEdge);
    return CustomPaint(
      foregroundPainter: const GlassShadowPainter(
        shadows: _glassTipShadows,
        borderRadius: _glassTipRadius,
      ),
      child: SharedBackdropPane(
        borderRadius: _glassTipRadius,
        look: meadowGlassTipLook,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _glassTipFill,
            border: edge,
            borderRadius: _glassTipRadius,
          ),
          child: SceneShade(
            color: _glassTipFill.withValues(alpha: 1),
            borderRadius: _glassTipRadius,
            inset: glassBorderWidth,
            child: CustomPaint(
              painter: GlassHighlightPainter(
                color: _glassTipHighlight,
                borderRadius: _glassTipRadius,
                insets: edge.dimensions as EdgeInsets,
              ),
              child: Padding(
                padding: compact
                    ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
                    : const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      tip.title,
                      maxLines: 1,
                      softWrap: false,
                      overflow: compact
                          ? TextOverflow.ellipsis
                          : TextOverflow.visible,
                      style: TextStyle(
                        fontFamily: TypographyTokens.serif,
                        fontSize: compact ? 15 : 16,
                        fontWeight: FontWeight.w500,
                        height: compact ? 1.15 : 1.1,
                        color: _glassTipInk,
                      ),
                    ),
                    SizedBox(height: compact ? 2 : 3),
                    Text(
                      tip.subtitle,
                      maxLines: 1,
                      softWrap: false,
                      overflow: compact
                          ? TextOverflow.ellipsis
                          : TextOverflow.visible,
                      style: TextStyle(
                        fontFamily: TypographyTokens.sans,
                        fontSize: compact ? 11.5 : 12,
                        fontWeight: FontWeight.w500,
                        color: _glassTipSubInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

MeadowPacer get _pacer => meadowPacer;

final MeadowSceneCache<MeadowSceneKey, _Geometry> _geometries =
    MeadowSceneCache<MeadowSceneKey, _Geometry>();

final MeadowSceneCache<_ImageKey, _SceneImages> _scenes =
    MeadowSceneCache<_ImageKey, _SceneImages>(
      onRelease: (_SceneImages scene) => scene.dispose(),
    );

bool _isAwake(AppLifecycleState? state, bool pausesWhenInactive) =>
    switch (state) {
      null || AppLifecycleState.resumed => true,
      AppLifecycleState.inactive => !pausesWhenInactive,
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => false,
    };

MeadowPalette _paletteOf(MeadowStage stage) => MeadowPalette.from(
  sky: stage.sky,
  morning: stage.morning,
  heavyShare: stage.year.heavyShare,
);

typedef _Parts = ({
  MeadowTerrain terrain,
  MeadowPlants plants,
  List<MeadowGrassBand> grass,
});

Future<_Parts> _generateGeometry(int seed, MeadowYear year) =>
    Isolate.run<_Parts>(() => _buildParts(seed, year));

_Parts _buildParts(int seed, MeadowYear year) {
  final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
  return (
    terrain: terrain,
    plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
    grass: buildMeadowGrass(seed: seed, terrain: terrain),
  );
}

_Hit? _hitTest(
  Offset world, {
  required _Geometry geometry,
  required int growthPoint,
}) {
  MeadowPlant? best;
  for (final MeadowPlant plant in geometry.plants.plants) {
    if (plant.hidden || plant.dayIndex >= growthPoint) {
      continue;
    }
    if (best != null && plant.y <= best.y) {
      continue;
    }
    final double reach =
        _headReach + _headSpread * plant.scale / meadowNearScale;
    for (final Offset head in plant.heads) {
      if ((head - world).distanceSquared < reach * reach) {
        best = plant;
        break;
      }
    }
  }
  if (best != null) {
    return _PlantHit(best);
  }
  final MeadowOldSpruce? spruce = geometry.terrain.forest.oldSpruce;
  if (spruce != null &&
      growthPoint > spruce.day &&
      world.dy > spruce.top &&
      world.dy < spruce.y &&
      (world.dx - spruce.x).abs() <
          spruce.width * 0.5 * (world.dy - spruce.top) / spruce.height +
              _spruceSlack) {
    return _SpruceHit(spruce);
  }
  return null;
}

sealed class _Hit {
  const _Hit();

  Offset get anchor;

  bool visibleAt(int growthPoint);

  MeadowTip tip(MeadowYear year);
}

final class _PlantHit extends _Hit {
  const _PlantHit(this.plant);

  final MeadowPlant plant;

  @override
  Offset get anchor {
    final Offset head = plant.heads.last;
    return Offset(head.dx, head.dy - _tipLift * plant.scale / meadowNearScale);
  }

  @override
  bool visibleAt(int growthPoint) => plant.dayIndex < growthPoint;

  @override
  MeadowTip tip(MeadowYear year) => meadowPlantTip(
    year: year.year,
    dayIndex: plant.dayIndex,
    mood: plant.mood,
    entries: plant.entries,
  );

  @override
  bool operator ==(Object other) =>
      other is _PlantHit && identical(other.plant, plant);

  @override
  int get hashCode => identityHashCode(plant);
}

final class _SpruceHit extends _Hit {
  const _SpruceHit(this.spruce);

  final MeadowOldSpruce spruce;

  @override
  Offset get anchor =>
      Offset(spruce.x, spruce.top + spruce.height * _spruceTipRow);

  @override
  bool visibleAt(int growthPoint) => growthPoint > spruce.day;

  @override
  MeadowTip tip(MeadowYear year) => meadowSpruceTip(year);

  @override
  bool operator ==(Object other) =>
      other is _SpruceHit && identical(other.spruce, spruce);

  @override
  int get hashCode => identityHashCode(spruce);
}

class _Geometry {
  const _Geometry({
    required this.seed,
    required this.year,
    required this.terrain,
    required this.plants,
    required this.grass,
  });

  final int seed;
  final MeadowYear year;
  final MeadowTerrain terrain;
  final MeadowPlants plants;
  final List<MeadowGrassBand> grass;

  MeadowSceneKey get cacheKey => MeadowSceneKey(seed: seed, year: year);
}

class _ImageKey {
  const _ImageKey({
    required this.geometry,
    required this.programs,
    required this.density,
  });

  final _Geometry geometry;
  final MeadowPrograms programs;
  final double density;

  @override
  bool operator ==(Object other) =>
      other is _ImageKey &&
      identical(other.geometry, geometry) &&
      identical(other.programs, programs) &&
      other.density == density;

  @override
  int get hashCode => Object.hash(
    identityHashCode(geometry),
    identityHashCode(programs),
    density,
  );
}

class _SceneImages {
  const _SceneImages({required this.key, required this.engine});

  final _ImageKey key;
  final MeadowEngine engine;

  int get imageBytes => engine.heldBytes;

  void dispose() {
    engine.dispose();
  }
}

enum _Advance { created, step, finished }

class _Build {
  _Build(this.key);

  final _ImageKey key;
  MeadowEngine? _engine;

  int get imageBytes => _engine?.heldBytes ?? 0;

  MeadowWork get nextWork {
    final MeadowEngine? engine = _engine;
    if (engine == null || !engine.ready) {
      return MeadowWork.layers;
    }
    return MeadowWork.finish;
  }

  _Advance advance() {
    final MeadowEngine? engine = _engine;
    if (engine == null) {
      final _Geometry geometry = key.geometry;
      _engine = MeadowEngine(
        terrain: geometry.terrain,
        plants: geometry.plants,
        grass: geometry.grass,
        density: key.density,
        programs: key.programs,
        handDrawn: true,
      );
      return _Advance.created;
    }
    return engine.step() ? _Advance.step : _Advance.finished;
  }

  _SceneImages finish() => _SceneImages(key: key, engine: _engine!);

  void dispose() {
    _engine?.dispose();
  }
}

class _EnginePainter extends CustomPainter {
  const _EnginePainter({
    required this.engine,
    required this.frame,
    required this.screen,
  });

  final MeadowEngine engine;
  final MeadowFrame frame;
  final MeadowScreen screen;

  @override
  void paint(Canvas canvas, Size size) {
    engine.paint(canvas, size, frame, screen: screen);
  }

  @override
  bool shouldRepaint(_EnginePainter oldDelegate) =>
      !identical(oldDelegate.engine, engine) ||
      !identical(oldDelegate.frame, frame);
}
