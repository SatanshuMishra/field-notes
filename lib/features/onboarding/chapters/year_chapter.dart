import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:field_notes/design/icons/glyph_cross_fade.dart';
import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/model/meadow_history.dart';
import 'package:field_notes/features/garden/model/meadow_land.dart';
import 'package:field_notes/features/garden/model/year_meadow_providers.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart'
    show meadowCream;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/calendar/model/calendar_month.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/model/meadow_year_replay.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/sky/sky_astronomy.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:field_notes/features/garden/widgets/meadow_full_screen.dart'
    show meadowFullScreenBackdrop, meadowSeasonPickOf;
import 'package:field_notes/features/garden/widgets/meadow_study_controls.dart'
    show meadowReplayLabel;
import 'package:field_notes/features/onboarding/chapters/sample_year.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_frame.dart';
import 'package:field_notes/features/onboarding/label_and_value.dart';
import 'package:field_notes/features/onboarding/onboarding_swipe.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String yearKicker = 'your meadow';
const String yearTitle = 'Your flowers grow here, all year.';
const String yearPickLead = 'Pick the meadow you like.';
const String yearWholeLabel = 'A whole year';
const String yearCaptionSidebar =
    'every flower is a day · the land is yours all year';
const String yearCaptionBottomBar =
    'every flower is a day · the land is yours all year';
const String meadowPreviousLabel = 'Previous meadow';
const String meadowShuffleLabel = 'A random meadow';
const String meadowNextLabel = 'Next meadow';
const String meadowNightLabel = 'Show it at night';
const String meadowDayLabel = 'Show it by day';
const String meadowPickingLabel = 'The meadow land you are picking';
const String meadowPickingFailed =
    "Couldn't open your meadows. Try again later.";
const String _hintTurn = 'Not quite right? Shuffle';
const String _hintEnd = ' for a new one.';

String meadowPickHintLabel(String lead) => '$lead $_hintTurn$_hintEnd';
const String yearSliderLabel = 'The sample year';
const String yearDragHint = 'Drag to look around';
const String yearMeadowLabel = 'A sample year in the meadow';
const Duration yearReplayDuration = Duration(seconds: 11);
const String _dragHintGone = 'year-drag-hint-gone';

const Key yearSliderKey = ValueKey<String>('year-slider');
const Key yearReplayKey = ValueKey<String>('year-replay');
const Key yearControlsKey = ValueKey<String>('year-controls');
const Key meadowPickingKey = ValueKey<String>('meadow-picking');
const Key meadowPickingControlsKey = ValueKey<String>(
  'meadow-picking-controls',
);
const Key meadowPickHintKey = ValueKey<String>('meadow-pick-hint');
const Key meadowPreviousKey = ValueKey<String>('meadow-previous');
const Key meadowShuffleKey = ValueKey<String>('meadow-shuffle');
const Key meadowNextKey = ValueKey<String>('meadow-next');
const Key meadowSkyKey = ValueKey<String>('meadow-sky');
const Key meadowShuffleTurnKey = ValueKey<String>('meadow-shuffle-turn');

const double _firstHour = 5;
const int _pickDayHour = 12;
const int _pickNightHour = 5;
const double _hourSpan = 16.8;
const int _skyMonth = 9;
const int _skyDay = 23;

const Color _glassFill = Color.fromRGBO(28, 22, 16, 0.5);
const Color _boxEdge = Color.fromRGBO(251, 243, 228, 0.35);
const Color _buttonEdge = Color.fromRGBO(251, 243, 228, 0.55);
const Color _trackRest = Color.fromRGBO(251, 243, 228, 0.35);
const Color _trackFill = Color(0xFFF2C14E);
const Color _shadeTop = Color.fromRGBO(20, 14, 8, 1);
const Color _textShadow = Color.fromRGBO(0, 0, 0, 1);

const double _target = 48;
const double _glassBorder = 1.5;
const double _phoneReplay = 52;
const double _phoneReplayGlyph = 18;
const int _balanceSteps = 12;
const double _boxBlurSigma = 4;
const double _buttonBlurSigma = 3;
const double _boxMaxWidth = 460;
const double _rowGap = 20;
const double _stackGap = 8;
const double _captionLift = 8;
const double _thumbRadius = 8;
const double _trackHeight = 4;
const double _replayStroke = 2.2;
const BorderRadius _sliderFocusRadius = BorderRadius.all(Radius.circular(9));

const Duration _headingRise = Duration(milliseconds: 600);
const Duration _headingDelay = Duration(milliseconds: 300);
const Duration _captionFade = Duration(milliseconds: 600);
const double _riseDistance = 14;

const Duration _shuffleTurn = Duration(milliseconds: 600);
const double _skyDarkAt = 0.45;
const double _macCircle = 46;
const double _macGap = 10;
const double _skyGap = 22;
const double _macRowBottom = 43 - _target / 2;
const double _disabledOpacity = 0.35;
const Color _dayTitleGlow = Color.fromRGBO(255, 248, 236, 1);
const List<Shadow> _sceneTitleShadow = <Shadow>[
  Shadow(
    color: Color.fromRGBO(0, 0, 0, 0.45),
    offset: Offset(0, 1),
    blurRadius: 4,
  ),
];
const double _backingAlpha = 0.7;
const double _bottomShadeAlpha = 0.6;
const double _bottomShadeReach = 40;
const double _backingBlur = 18;
const double _backingInset = 8;
const List<(double, double)> _haloLayers = <(double, double)>[
  (2, 1),
  (5, 0.95),
  (10, 0.85),
  (18, 0.6),
];

const int _lastIndex = sampleYearDays - 1;

String yearMonthLabel(int day) {
  if (day >= sampleYearDays) {
    return yearWholeLabel;
  }
  final int index = day.clamp(0, _lastIndex);
  return monthName(DateTime(sampleYearNumber, 1, 1 + index).month);
}

String yearDaysLabel(int day) =>
    '${day.clamp(0, sampleYearDays)} of $sampleYearDays days';

double yearHourAt(int day) =>
    _firstHour + day.clamp(0, sampleYearDays) / sampleYearDays * _hourSpan;

DateTime yearSkyInstant(int day) => DateTime(
  sampleYearNumber,
  _skyMonth,
  _skyDay,
  0,
  (yearHourAt(day) * Duration.minutesPerHour).round(),
);

@immutable
class _YearMetrics {
  const _YearMetrics({
    required this.headingPadding,
    required this.headingAlign,
    required this.balanced,
    required this.kickerSize,
    required this.titleSize,
    required this.titleHeight,
    required this.titleShadowBlur,
    required this.titleShadowAlpha,
    required this.shadeHeight,
    required this.shadeAlpha,
    required this.controls,
    required this.boxRadius,
    required this.boxPadding,
    required this.monthSize,
    required this.daysSize,
    required this.captionSize,
    required this.sliderHeight,
    required this.sliderReach,
  });

  static const _YearMetrics sidebar = _YearMetrics(
    headingPadding: EdgeInsets.fromLTRB(40, onboardingTitleTop, 40, 0),
    headingAlign: TextAlign.center,
    balanced: false,
    kickerSize: 21,
    titleSize: 44,
    titleHeight: 1.05,
    titleShadowBlur: 16,
    titleShadowAlpha: 0.4,
    shadeHeight: 200,
    shadeAlpha: 0.42,
    controls: EdgeInsets.fromLTRB(56, 0, 56, 84),
    boxRadius: 14,
    boxPadding: EdgeInsets.fromLTRB(15, 11, 15, 0),
    monthSize: 22,
    daysSize: 11,
    captionSize: 19,
    sliderHeight: _target,
    sliderReach: EdgeInsets.zero,
  );

  static const _YearMetrics bottomBar = _YearMetrics(
    headingPadding: EdgeInsets.fromLTRB(20, onboardingPhoneTitleTop, 20, 0),
    headingAlign: TextAlign.start,
    balanced: true,
    kickerSize: 18,
    titleSize: 28,
    titleHeight: 1.08,
    titleShadowBlur: 14,
    titleShadowAlpha: 0.45,
    shadeHeight: 220,
    shadeAlpha: 0.55,
    controls: EdgeInsets.fromLTRB(12, 0, 12, onboardingControlBarReserve + 12),
    boxRadius: 20,
    boxPadding: EdgeInsets.fromLTRB(14, 9, 14, 0),
    monthSize: 20,
    daysSize: 11,
    captionSize: 17,
    sliderHeight: 32,
    sliderReach: EdgeInsets.only(top: 4, bottom: 8),
  );

  final EdgeInsets headingPadding;
  final TextAlign headingAlign;
  final bool balanced;
  final double kickerSize;
  final double titleSize;
  final double titleHeight;
  final double titleShadowBlur;
  final double titleShadowAlpha;
  final double shadeHeight;
  final double shadeAlpha;
  final EdgeInsets controls;
  final double boxRadius;
  final EdgeInsets boxPadding;
  final double monthSize;
  final double daysSize;
  final double captionSize;
  final double sliderHeight;
  final EdgeInsets sliderReach;

  static _YearMetrics of(ShellLayout layout) => switch (layout) {
    ShellLayout.sidebar => sidebar,
    ShellLayout.bottomBar => bottomBar,
  };
}

class MeadowShuffleTurn extends Notifier<bool> {
  @override
  bool build() => false;

  void markTurned() => state = true;
}

final NotifierProvider<MeadowShuffleTurn, bool> meadowShuffleTurnedProvider =
    NotifierProvider<MeadowShuffleTurn, bool>(MeadowShuffleTurn.new);

bool _skyIsDark(double night) => night >= _skyDarkAt;

DateTime _pickingInstant({required bool night}) => DateTime(
  sampleYearNumber,
  _skyMonth,
  _skyDay,
  night ? _pickNightHour : _pickDayHour,
);

class YearChapter extends ConsumerStatefulWidget {
  const YearChapter({super.key, required this.layout});

  final ShellLayout layout;

  @override
  ConsumerState<YearChapter> createState() => _YearChapterState();
}

class _YearChapterState extends ConsumerState<YearChapter>
    with SingleTickerProviderStateMixin {
  final MeadowYear _year = buildSampleMeadowYear();
  late final MeadowYearReplay _replay;
  bool _started = false;
  bool _growAnimated = false;
  bool _picked = false;
  late bool _dragged =
      PageStorage.maybeOf(context)
          ?.readState(context, identifier: _dragHintGone) ==
      true;

  @override
  void initState() {
    super.initState();
    _replay = MeadowYearReplay(
      vsync: this,
      duration: yearReplayDuration,
      onGrowth: _grown,
    );
  }

  @override
  void dispose() {
    _replay.dispose();
    super.dispose();
  }

  OnboardingController get _controller =>
      ref.read(onboardingControllerProvider.notifier);

  void _shown() {
    if (_started) {
      return;
    }
    _started = true;
    _play();
  }

  void _play() => _replay.start(
    limit: sampleYearDays,
    reduceMotion: MediaQuery.disableAnimationsOf(context),
  );

  void _grown(int point, bool animated) {
    if (animated != _growAnimated) {
      setState(() => _growAnimated = animated);
    }
    _controller.setYearDay(point, scrubbed: false);
  }

  void _scrub(int day) {
    _replay.stop();
    if (_growAnimated) {
      setState(() => _growAnimated = false);
    }
    _controller.setYearDay(day, scrubbed: true);
  }

  void _meadowDragged() {
    if (!_dragged) {
      PageStorage.maybeOf(context)
          ?.writeState(context, true, identifier: _dragHintGone);
      setState(() => _dragged = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ({bool picking, int? land, int day})? phase = ref.watch(
      onboardingControllerProvider.select(
        (OnboardingFlow flow) => switch (flow) {
          OnboardingFlowRunning(:final OnboardingDraft draft) => (
            picking: draft.yearPicking,
            land: draft.yearLand,
            day: draft.yearDay,
          ),
          OnboardingFlowHidden() || OnboardingFlowMap() => null,
        },
      ),
    );
    if (phase == null) {
      return const SizedBox.expand();
    }
    if (phase.picking) {
      _picked = true;
      return MeadowPickingStage(
        key: meadowPickingKey,
        year: ref.watch(skyClockProvider)().year,
        layout: widget.layout,
        kicker: yearKicker,
        title: yearTitle,
        hintLead: yearPickLead,
        onLandShown: _controller.showYearLand,
      );
    }
    final int? land = phase.land;
    if (land == null) {
      return const ColoredBox(color: meadowFullScreenBackdrop);
    }
    return _growing(land, phase.day);
  }

  Widget _growing(int land, int yearDay) {
    final SkyLocation location =
        ref.watch(skyLocationProvider).value ??
        resolveSkyLocation(null, DateTime.now().timeZoneOffset);
    final DateTime instant = yearSkyInstant(yearDay);
    final SkyScene sky = skySceneAt(
      instant,
      location.latitude,
      location.longitude,
    );
    final ShellLayout layout = widget.layout;
    final _YearMetrics metrics = _YearMetrics.of(layout);
    return SizedBox.expand(
      child: ColoredBox(
        color: meadowFullScreenBackdrop,
        child: SharedBackdrop(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              NoSwipe(
                child: MeadowStage(
                  year: _year,
                  seed: land,
                  sky: sky,
                  morning:
                      sunPosition(
                        instant,
                        location.latitude,
                        location.longitude,
                      ).azimuth <
                      0,
                  mode: MeadowSceneMode.full,
                  compact: false,
                  growthPoint: yearDay,
                  growAnimated: _growAnimated,
                  seasonPick: meadowSeasonPickOf(ref),
                  latitude: location.latitude,
                  semanticLabel: yearMeadowLabel,
                  onDragged: _meadowDragged,
                  readyOverlay: _ReadySignal(
                    onShown: _shown,
                    child: _Controls(
                      key: yearControlsKey,
                      layout: layout,
                      metrics: metrics,
                      day: yearDay,
                      hinted: !_dragged,
                      onScrub: _scrub,
                      onReplay: _play,
                    ),
                  ),
                ),
              ),
              _TopShade(metrics: metrics),
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                child: OnboardingSwipeLayer(
                  child: _Rise(
                    rises: !_picked,
                    child: _Heading(
                      metrics: metrics,
                      kicker: yearKicker,
                      title: yearTitle,
                      night: sky.night,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _blursItsOwnBackdrop(BuildContext context) =>
    !(SharedBackdrop.maybeOf(context)?.holdsCopy ?? false);

class _TopShade extends StatelessWidget {
  const _TopShade({required this.metrics});

  final _YearMetrics metrics;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      top: 0,
      right: 0,
      height: metrics.shadeHeight,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                _shadeTop.withValues(alpha: metrics.shadeAlpha),
                _shadeTop.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

List<Shadow> _headingHalo(Color halo) => <Shadow>[
  for (final (double blur, double alpha) in _haloLayers)
    Shadow(
      color: halo.withValues(alpha: alpha),
      blurRadius: blur,
    ),
];

class _Backing extends StatelessWidget {
  const _Backing({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Positioned(
          left: -_backingInset,
          top: -_backingInset,
          right: -_backingInset,
          bottom: -_backingInset,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                boxShadow: <BoxShadow>[
                  BoxShadow(color: color, blurRadius: _backingBlur),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

enum _HeadingLook { haloed, cream }

class _Heading extends StatelessWidget {
  const _Heading({
    required this.metrics,
    required this.kicker,
    required this.title,
    required this.night,
    this.look = _HeadingLook.haloed,
  });

  final _YearMetrics metrics;
  final String kicker;
  final String title;
  final double night;
  final _HeadingLook look;

  Widget _behind(Color backing, Widget child) => switch (look) {
    _HeadingLook.haloed => _Backing(color: backing, child: child),
    _HeadingLook.cream => child,
  };

  @override
  Widget build(BuildContext context) {
    final bool centred = metrics.headingAlign == TextAlign.center;
    final bool cream = look == _HeadingLook.cream;
    final bool dark = _skyIsDark(night);
    final Color haloColor = dark ? _textShadow : _dayTitleGlow;
    final List<Shadow> glow = cream
        ? _sceneTitleShadow
        : _headingHalo(haloColor);
    final Color backing = haloColor.withValues(alpha: _backingAlpha);
    final TextStyle titleStyle = TextStyle(
      fontFamily: TypographyTokens.serif,
      fontSize: metrics.titleSize,
      fontWeight: FontWeight.w500,
      height: metrics.titleHeight,
      color: dark || cream
          ? FieldNotesColors.light.composerPaper
          : FieldNotesColors.light.ink,
      shadows: glow,
    );
    final EdgeInsets around = metrics.headingPadding;
    return Semantics(
      container: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          around.left,
          around.top + MediaQuery.paddingOf(context).top,
          around.right,
          0,
        ),
        child: Align(
          alignment: centred ? Alignment.topCenter : Alignment.topLeft,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: centred
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: <Widget>[
              _behind(
                backing,
                Text(
                  kicker,
                  textAlign: metrics.headingAlign,
                  style: TextStyle(
                    fontFamily: TypographyTokens.accent,
                    fontSize: metrics.kickerSize,
                    fontWeight: FontWeight.w600,
                    color: cream
                        ? FieldNotesColors.light.composerPaper
                        : dark
                        ? FieldNotesColors.dark.accentInk
                        : FieldNotesColors.light.accentInk,
                    shadows: glow,
                  ),
                ),
              ),
              Semantics(
                header: true,
                child: _behind(
                  backing,
                  metrics.balanced
                      ? _BalancedTitle(
                          text: title,
                          style: titleStyle,
                          align: metrics.headingAlign,
                        )
                      : Text(
                          title,
                          textAlign: metrics.headingAlign,
                          style: titleStyle,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MeadowPickingStage extends ConsumerStatefulWidget {
  const MeadowPickingStage({
    super.key,
    required this.year,
    required this.layout,
    required this.kicker,
    required this.title,
    required this.hintLead,
    required this.onLandShown,
    this.locked = false,
  });

  final int year;
  final ShellLayout layout;
  final String kicker;
  final String title;
  final String hintLead;
  final ValueChanged<int> onLandShown;
  final bool locked;

  @override
  ConsumerState<MeadowPickingStage> createState() => _MeadowPickingStageState();
}

class _MeadowPickingStageState extends ConsumerState<MeadowPickingStage>
    with SingleTickerProviderStateMixin {
  final MeadowYear _sample = buildSampleMeadowYear();
  final math.Random _random = math.Random();
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: _shuffleTurn,
  );
  late final Animation<double> _turns = _turn.drive(const _OneTurn());
  int? _start;
  MeadowHistory _history = MeadowHistory.start();
  final FocusNode _previousFocus = FocusNode(debugLabel: 'meadow-previous');
  final FocusNode _shuffleFocus = FocusNode(debugLabel: 'meadow-shuffle');
  final FocusNode _nextFocus = FocusNode(debugLabel: 'meadow-next');
  bool _night = false;
  bool _turnChecked = false;
  int? _reported;

  @override
  void dispose() {
    _previousFocus.dispose();
    _shuffleFocus.dispose();
    _nextFocus.dispose();
    _turn.dispose();
    super.dispose();
  }

  void _turnOnce() {
    if (_turnChecked || widget.locked) {
      return;
    }
    _turnChecked = true;
    if (ref.read(meadowShuffleTurnedProvider)) {
      return;
    }
    if (!MediaQuery.disableAnimationsOf(context)) {
      _turn.forward(from: 0);
    }
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        ref.read(meadowShuffleTurnedProvider.notifier).markTurned();
      }
    });
  }

  void _report(int shown) {
    if (_reported == shown) {
      return;
    }
    _reported = shown;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted && _reported == shown) {
        widget.onLandShown(shown);
      }
    });
  }

  void _move(MeadowHistory history) {
    final FocusNode? handOff = _focusLeftBy(history);
    setState(() => _history = history);
    if (handOff != null) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) {
          handOff.requestFocus();
        }
      });
    }
  }

  FocusNode? _focusLeftBy(MeadowHistory history) {
    if (_previousFocus.hasFocus && !history.canGoBack) {
      return history.canGoForward ? _nextFocus : _shuffleFocus;
    }
    if (_nextFocus.hasFocus && !history.canGoForward) {
      return history.canGoBack ? _previousFocus : _shuffleFocus;
    }
    return null;
  }

  void _toggleSky() => setState(() => _night = !_night);

  int? _startFrom(AsyncValue<int> key, AsyncValue<Map<int, int>> lands) {
    final int? start = _start;
    if (start != null) {
      return start;
    }
    final int? meadowKey = key.value;
    final Map<int, int>? picks = lands.value;
    if (meadowKey == null || picks == null) {
      return null;
    }
    return _start = meadowLandSeed(
      key: meadowKey,
      year: widget.year,
      picks: picks,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<int> key = ref.watch(meadowKeyProvider);
    final AsyncValue<Map<int, int>> lands = ref.watch(meadowYearLandsProvider);
    final int? start = _startFrom(key, lands);
    final SkyLocation location =
        ref.watch(skyLocationProvider).value ??
        resolveSkyLocation(null, DateTime.now().timeZoneOffset);
    final DateTime instant = _pickingInstant(night: _night);
    final SkyScene sky = skySceneAt(
      instant,
      location.latitude,
      location.longitude,
    );
    final ShellLayout layout = widget.layout;
    final _YearMetrics metrics = _YearMetrics.of(layout);
    final int? shown = start == null
        ? null
        : candidateLand(
            start: start,
            index: widget.locked ? 0 : _history.current,
          );
    if (shown != null) {
      _report(shown);
      _turnOnce();
    }
    return SizedBox.expand(
      child: ColoredBox(
        color: meadowFullScreenBackdrop,
        child: SharedBackdrop(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (shown != null) ...<Widget>[
                NoSwipe(
                  child: MeadowStage(
                    year: _sample,
                    seed: shown,
                    sky: sky,
                    morning:
                        sunPosition(
                          instant,
                          location.latitude,
                          location.longitude,
                        ).azimuth <
                        0,
                    mode: MeadowSceneMode.full,
                    compact: false,
                    growthPoint: 0,
                    seasonPick: meadowSeasonPickOf(ref),
                    latitude: location.latitude,
                    semanticLabel: meadowPickingLabel,
                  ),
                ),
                _TopShade(metrics: metrics),
              ] else if (lands.hasError && !lands.isLoading)
                const _PickingFailed(),
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                child: OnboardingSwipeLayer(
                  child: _Rise(
                    rises: true,
                    child: _Heading(
                      metrics: metrics,
                      kicker: widget.kicker,
                      title: widget.title,
                      night: sky.night,
                      look: _HeadingLook.cream,
                    ),
                  ),
                ),
              ),
              if (shown != null) _pickControls(context, metrics),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pickControls(BuildContext context, _YearMetrics metrics) {
    final ShellLayout layout = widget.layout;
    final bool phone = layout == ShellLayout.bottomBar;
    final double gap = phone ? _stackGap : _macGap;
    final bool locked = widget.locked;
    final double gesture = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final Widget sky = _PickCircle(
      key: meadowSkyKey,
      layout: layout,
      label: _night ? meadowDayLabel : meadowNightLabel,
      onPressed: _toggleSky,
      glyph: GlyphCrossFade(
        child: MeadowGlyph(
          key: ValueKey<bool>(_night),
          path: _night ? meadowSun : meadowMoon,
          size: _glyphSize(layout),
          color: meadowCream,
          stroke: 2.2,
        ),
      ),
    );
    final Widget group = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!locked) ...<Widget>[
          _PickCircle(
            key: meadowPreviousKey,
            focusNode: _previousFocus,
            layout: layout,
            label: meadowPreviousLabel,
            onPressed: _history.canGoBack
                ? () => _move(_history.previous())
                : null,
            glyph: _plainGlyph(meadowBackChevron, layout),
          ),
          SizedBox(width: gap),
          _PickCircle(
            key: meadowShuffleKey,
            focusNode: _shuffleFocus,
            layout: layout,
            label: meadowShuffleLabel,
            onPressed: () =>
                _move(_history.shuffled(shuffledCandidateIndex(_random))),
            glyph: RotationTransition(
              key: meadowShuffleTurnKey,
              turns: _turns,
              child: _plainGlyph(meadowShuffle, layout),
            ),
          ),
          SizedBox(width: gap),
          _PickCircle(
            key: meadowNextKey,
            focusNode: _nextFocus,
            layout: layout,
            label: meadowNextLabel,
            onPressed: _history.canGoForward
                ? () => _move(_history.next())
                : null,
            glyph: _plainGlyph(meadowNextChevron, layout),
          ),
          const SizedBox(width: _skyGap),
        ],
        sky,
      ],
    );
    final bool row = !phone;
    return Positioned(
      left: row ? 0 : metrics.controls.left,
      right: row ? 0 : metrics.controls.right,
      bottom: row ? _macRowBottom : gesture + metrics.controls.bottom,
      child: OnboardingSwipeLayer(
        child: Center(
          child: Builder(
            builder: (BuildContext scoped) => GlassSamplingRegion(
              enabled: !locked && _blursItsOwnBackdrop(scoped),
              child: Column(
                key: meadowPickingControlsKey,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (!locked) ...<Widget>[
                    _PickHint(phone: phone, lead: widget.hintLead),
                    SizedBox(height: phone ? 12 : 14),
                  ],
                  group,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OneTurn extends Animatable<double> {
  const _OneTurn();

  @override
  double transform(double t) => t >= 1 ? 0 : Curves.easeInOut.transform(t);
}

double _glyphSize(ShellLayout layout) => switch (layout) {
  ShellLayout.sidebar => 17,
  ShellLayout.bottomBar => 16,
};

Widget _plainGlyph(Path path, ShellLayout layout) => MeadowGlyph(
  path: path,
  size: _glyphSize(layout),
  color: meadowCream,
  stroke: 2.2,
);

class _PickingFailed extends StatelessWidget {
  const _PickingFailed();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Semantics(
          liveRegion: true,
          child: Text(
            meadowPickingFailed,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TypographyTokens.sans,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: FieldNotesColors.light.composerPaper,
            ),
          ),
        ),
      ),
    );
  }
}

class _PickHint extends StatelessWidget {
  const _PickHint({required this.phone, required this.lead});

  final bool phone;
  final String lead;

  @override
  Widget build(BuildContext context) {
    final double size = phone ? 15.5 : 17;
    final TextStyle style = TextStyle(
      fontFamily: TypographyTokens.serif,
      fontStyle: FontStyle.italic,
      fontSize: size,
      fontWeight: FontWeight.w500,
      height: 1.25,
      color: meadowCream,
      shadows: const <Shadow>[
        Shadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 1)),
        Shadow(color: Color(0x66000000), blurRadius: 14),
      ],
    );
    return Semantics(
      key: meadowPickHintKey,
      container: true,
      label: meadowPickHintLabel(lead),
      child: ExcludeSemantics(
        child: Text.rich(
          TextSpan(
            style: style,
            children: <InlineSpan>[
              TextSpan(text: '$lead\n$_hintTurn '),
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    boxShadow: <BoxShadow>[
                      BoxShadow(color: Color(0x40000000), blurRadius: 8),
                    ],
                    shape: BoxShape.circle,
                  ),
                  child: MeadowGlyph(
                    path: meadowShuffle,
                    size: size + 2,
                    color: meadowCream,
                  ),
                ),
              ),
              const TextSpan(text: _hintEnd),
            ],
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _PickCircle extends StatelessWidget {
  const _PickCircle({
    super.key,
    required this.layout,
    required this.label,
    required this.onPressed,
    required this.glyph,
    this.focusNode,
  });

  final ShellLayout layout;
  final String label;
  final VoidCallback? onPressed;
  final Widget glyph;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final double face = switch (layout) {
      ShellLayout.sidebar => _macCircle,
      ShellLayout.bottomBar => _target,
    };
    final BorderRadius round = BorderRadius.all(Radius.circular(face / 2));
    final bool enabled = onPressed != null;
    return Pressable(
      label: label,
      tooltip: label,
      iconOnly: true,
      onPressed: onPressed,
      focusNode: focusNode,
      surface: FocusRingSurface.dark,
      shape: HoverShape.circle,
      borderRadius: round,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => SizedBox.square(
        dimension: _target,
        child: Center(
          child: Opacity(
            opacity: enabled ? 1 : _disabledOpacity,
            child: HoverFill(
              hovered: hovered,
              borderRadius: round,
              surface: FocusRingSurface.dark,
              shape: HoverShape.circle,
              child: GlassSurface(
                tone: GlassTone.scene,
                borderRadius: round,
                child: SizedBox.square(
                  dimension: face,
                  child: Center(child: glyph),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BalancedTitle extends StatelessWidget {
  const _BalancedTitle({
    required this.text,
    required this.style,
    required this.align,
  });

  final String text;
  final TextStyle style;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double room = constraints.maxWidth;
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        final TextDirection direction = Directionality.of(context);
        final TextStyle effective = DefaultTextStyle.of(context).style
            .merge(style);
        int linesAt(double width) {
          final TextPainter painter = TextPainter(
            text: TextSpan(text: text, style: effective),
            textAlign: align,
            textDirection: direction,
            textScaler: scaler,
          )..layout(maxWidth: width);
          final int lines = painter.computeLineMetrics().length;
          painter.dispose();
          return lines;
        }

        final double width = room.isFinite ? _narrowest(room, linesAt) : room;
        return SizedBox(
          width: width.isFinite ? width : null,
          child: Text(text, textAlign: align, style: style),
        );
      },
    );
  }

  static double _narrowest(double room, int Function(double width) linesAt) {
    final int lines = linesAt(room);
    if (lines <= 1) {
      return room;
    }
    double low = room / lines;
    double high = room;
    for (int step = 0; step < _balanceSteps; step++) {
      final double middle = (low + high) / 2;
      if (linesAt(middle) > lines) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return math.min(room, high.ceilToDouble());
  }
}

class _ReadySignal extends StatefulWidget {
  const _ReadySignal({required this.onShown, required this.child});

  final VoidCallback onShown;
  final Widget child;

  @override
  State<_ReadySignal> createState() => _ReadySignalState();
}

class _ReadySignalState extends State<_ReadySignal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        widget.onShown();
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Controls extends StatelessWidget {
  const _Controls({
    super.key,
    required this.layout,
    required this.metrics,
    required this.day,
    required this.hinted,
    required this.onScrub,
    required this.onReplay,
  });

  final ShellLayout layout;
  final _YearMetrics metrics;
  final int day;
  final bool hinted;
  final ValueChanged<int> onScrub;
  final VoidCallback onReplay;

  bool get _whole => day >= sampleYearDays;

  @override
  Widget build(BuildContext context) {
    final Widget scene = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExcludeSemantics(
          child: _Backing(
            color: _textShadow.withValues(alpha: _backingAlpha),
            child: LabelAndValue(
              label: yearMonthLabel(day),
              labelStyle: TextStyle(
                fontFamily: TypographyTokens.accent,
                fontSize: metrics.monthSize,
                fontWeight: FontWeight.w700,
                height: 1,
                color: FieldNotesColors.light.composerPaper,
              ),
              value: yearDaysLabel(day),
              valueStyle: TextStyle(
                fontFamily: TypographyTokens.sans,
                fontSize: metrics.daysSize,
                fontWeight: FontWeight.w600,
                color: FieldNotesColors.light.composerPaper,
              ),
            ),
          ),
        ),
        _YearSlider(
          day: day,
          height: metrics.sliderHeight,
          reach: metrics.sliderReach,
          onChanged: onScrub,
        ),
      ],
    );
    final String caption = switch (layout) {
      ShellLayout.sidebar => yearCaptionSidebar,
      ShellLayout.bottomBar => yearCaptionBottomBar,
    };
    final Widget? shownCaption = _whole
        ? _Caption(text: caption, size: metrics.captionSize, layout: layout)
        : null;
    final List<Widget> hint = hinted
        ? const <Widget>[
            IgnorePointer(
              child: ExcludeSemantics(
                child: Center(child: MeadowHintPill(text: yearDragHint)),
              ),
            ),
            SizedBox(height: _stackGap),
          ]
        : const <Widget>[];
    final double gesture = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (layout == ShellLayout.bottomBar)
          _BottomShade(
            height: gesture + onboardingControlBarReserve + _bottomShadeReach,
          ),
        Positioned(
          left: metrics.controls.left,
          right: metrics.controls.right,
          bottom: gesture + metrics.controls.bottom,
          child: OnboardingSwipeLayer(
            child: GlassSamplingRegion(
              enabled: _blursItsOwnBackdrop(context),
              child: switch (layout) {
                ShellLayout.sidebar => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    ...hint,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: _boxMaxWidth,
                            ),
                            child: _GlassBox(metrics: metrics, child: scene),
                          ),
                        ),
                        const SizedBox(width: _rowGap),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(
                              bottom: _captionLift,
                            ),
                            child: Align(
                              alignment: Alignment.bottomRight,
                              child: shownCaption ?? const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        const SizedBox(width: _rowGap),
                        _ReplayButton(
                          key: yearReplayKey,
                          layout: layout,
                          onPressed: onReplay,
                        ),
                      ],
                    ),
                  ],
                ),
                ShellLayout.bottomBar => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (shownCaption != null) ...<Widget>[
                      Center(child: shownCaption),
                      const SizedBox(height: _stackGap),
                    ],
                    ...hint,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: GlassSurface(
                            tone: GlassTone.scene,
                            tint: _glassFill,
                            borderRadius: BorderRadius.all(
                              Radius.circular(metrics.boxRadius),
                            ),
                            padding:
                                metrics.boxPadding +
                                const EdgeInsets.all(glassBorderWidth),
                            child: scene,
                          ),
                        ),
                        const SizedBox(width: _stackGap),
                        _ReplayButton(
                          key: yearReplayKey,
                          layout: layout,
                          onPressed: onReplay,
                        ),
                      ],
                    ),
                  ],
                ),
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _BottomShade extends StatelessWidget {
  const _BottomShade({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                _shadeTop.withValues(alpha: 0),
                _shadeTop.withValues(alpha: _bottomShadeAlpha),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassBox extends StatelessWidget {
  const _GlassBox({required this.metrics, required this.child});

  final _YearMetrics metrics;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.all(
      Radius.circular(metrics.boxRadius),
    );
    return SharedBackdropPane(
      borderRadius: radius,
      fallback: ui.ImageFilter.blur(
        sigmaX: _boxBlurSigma,
        sigmaY: _boxBlurSigma,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _glassFill,
          border: Border.all(color: _boxEdge, width: _glassBorder),
          borderRadius: radius,
        ),
        child: Padding(
          padding: metrics.boxPadding + const EdgeInsets.all(_glassBorder),
          child: child,
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({
    required this.text,
    required this.size,
    required this.layout,
  });

  final String text;
  final double size;
  final ShellLayout layout;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: _FadeIn(
        child: Text(
          text,
          textAlign: layout == ShellLayout.sidebar
              ? TextAlign.end
              : TextAlign.center,
          style: TextStyle(
            fontFamily: TypographyTokens.accent,
            fontSize: size,
            fontWeight: FontWeight.w600,
            color: FieldNotesColors.light.composerPaper,
            shadows: <Shadow>[
              Shadow(
                color: _textShadow.withValues(alpha: 0.5),
                offset: const Offset(0, 1),
                blurRadius: 10,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplayButton extends StatelessWidget {
  const _ReplayButton({
    super.key,
    required this.layout,
    required this.onPressed,
  });

  final ShellLayout layout;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return switch (layout) {
      ShellLayout.sidebar => _sidebarFace(),
      ShellLayout.bottomBar => _bottomBarFace(),
    };
  }

  Widget _sidebarFace() {
    const BorderRadius radius = BorderRadius.all(Radius.circular(11));
    return Pressable(
      label: meadowReplayLabel,
      tooltip: meadowReplayLabel,
      iconOnly: true,
      onPressed: onPressed,
      surface: FocusRingSurface.dark,
      borderRadius: radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: _target,
          minHeight: _target,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: HoverFill(
            hovered: hovered,
            borderRadius: radius,
            surface: FocusRingSurface.dark,
            child: SharedBackdropPane(
              borderRadius: radius,
              fallback: ui.ImageFilter.blur(
                sigmaX: _buttonBlurSigma,
                sigmaY: _buttonBlurSigma,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _glassFill,
                  border: Border.all(color: _buttonEdge, width: _glassBorder),
                  borderRadius: radius,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(10 + _glassBorder),
                  child: _ReplayGlyph(size: 16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBarFace() {
    const BorderRadius round = BorderRadius.all(
      Radius.circular(_phoneReplay / 2),
    );
    return Pressable(
      label: meadowReplayLabel,
      tooltip: meadowReplayLabel,
      iconOnly: true,
      onPressed: onPressed,
      surface: FocusRingSurface.dark,
      shape: HoverShape.circle,
      borderRadius: round,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => HoverFill(
        hovered: hovered,
        borderRadius: round,
        surface: FocusRingSurface.dark,
        shape: HoverShape.circle,
        child: const GlassSurface(
          tone: GlassTone.scene,
          borderRadius: round,
          child: SizedBox.square(
            dimension: _phoneReplay,
            child: Center(child: _ReplayGlyph(size: _phoneReplayGlyph)),
          ),
        ),
      ),
    );
  }
}

class _ReplayGlyph extends StatelessWidget {
  const _ReplayGlyph({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ReplayGlyphPainter(color: FieldNotesColors.light.composerPaper),
    );
  }
}

class _ReplayGlyphPainter extends CustomPainter {
  const _ReplayGlyphPainter({required this.color});

  final Color color;

  static const double _viewBox = 24;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.shortestSide / _viewBox);
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _replayStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(
      Path()
        ..moveTo(4, 12)
        ..relativeArcToPoint(
          const Offset(2.4, -5.7),
          radius: const Radius.circular(8),
          largeArc: true,
          clockwise: false,
        )
        ..moveTo(4, 4)
        ..lineTo(4, 9)
        ..lineTo(9, 9),
      stroke,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ReplayGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _NudgeIntent extends Intent {
  const _NudgeIntent(this.days);

  final int days;
}

class _EdgeIntent extends Intent {
  const _EdgeIntent({required this.toEnd});

  final bool toEnd;
}

const Map<ShortcutActivator, Intent> _sliderKeys = <ShortcutActivator, Intent>{
  SingleActivator(LogicalKeyboardKey.arrowRight): _NudgeIntent(1),
  SingleActivator(LogicalKeyboardKey.arrowUp): _NudgeIntent(1),
  SingleActivator(LogicalKeyboardKey.arrowLeft): _NudgeIntent(-1),
  SingleActivator(LogicalKeyboardKey.arrowDown): _NudgeIntent(-1),
  SingleActivator(LogicalKeyboardKey.home): _EdgeIntent(toEnd: false),
  SingleActivator(LogicalKeyboardKey.end): _EdgeIntent(toEnd: true),
};

String _describe(int day) => '${yearMonthLabel(day)}, ${yearDaysLabel(day)}';

class _YearSlider extends StatelessWidget {
  const _YearSlider({
    required this.day,
    required this.height,
    required this.reach,
    required this.onChanged,
  });

  final int day;
  final double height;
  final EdgeInsets reach;
  final ValueChanged<int> onChanged;

  int get _current => day.clamp(0, sampleYearDays);

  void _set(int next) {
    final int clamped = next.clamp(0, sampleYearDays);
    if (clamped != _current) {
      onChanged(clamped);
    }
  }

  void _seek(double dx, double width) {
    final double span = width - _thumbRadius * 2;
    if (!span.isFinite || span <= 0) {
      return;
    }
    final double fraction = ((dx - _thumbRadius) / span).clamp(0.0, 1.0);
    onChanged((fraction * sampleYearDays).round());
  }

  @override
  Widget build(BuildContext context) {
    final int current = _current;
    final bool canGrow = current < sampleYearDays;
    final bool canShrink = current > 0;
    return Shortcuts(
      shortcuts: _sliderKeys,
      child: Actions(
        actions: <Type, Action<Intent>>{
          _NudgeIntent: CallbackAction<_NudgeIntent>(
            onInvoke: (_NudgeIntent intent) {
              _set(current + intent.days);
              return null;
            },
          ),
          _EdgeIntent: CallbackAction<_EdgeIntent>(
            onInvoke: (_EdgeIntent intent) {
              _set(intent.toEnd ? sampleYearDays : 0);
              return null;
            },
          ),
        },
        child: Semantics(
          container: true,
          slider: true,
          label: yearSliderLabel,
          value: _describe(current),
          increasedValue: canGrow ? _describe(current + 1) : null,
          decreasedValue: canShrink ? _describe(current - 1) : null,
          onIncrease: canGrow ? () => _set(current + 1) : null,
          onDecrease: canShrink ? () => _set(current - 1) : null,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onHorizontalDragStart: (DragStartDetails details) =>
                    _seek(details.localPosition.dx, width),
                onHorizontalDragUpdate: (DragUpdateDetails details) =>
                    _seek(details.localPosition.dx, width),
                child: ExcludeSemantics(
                  child: Pressable(
                    label: yearSliderLabel,
                    onPressedAt: (Offset at) => _seek(at.dx, width),
                    surface: FocusRingSurface.dark,
                    borderRadius: _sliderFocusRadius,
                    child: Padding(
                      padding: reach,
                      child: SizedBox(
                        key: yearSliderKey,
                        width: width,
                        height: height,
                        child: CustomPaint(
                          painter: _TrackPainter(
                            fraction: current / sampleYearDays,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter({required this.fraction});

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    const double left = _thumbRadius;
    final double right = size.width - _thumbRadius;
    if (right <= left) {
      return;
    }
    final double centre = size.height / 2;
    const Radius round = Radius.circular(_trackHeight / 2);
    final double thumb = left + (right - left) * fraction.clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromLTRBR(
        left,
        centre - _trackHeight / 2,
        right,
        centre + _trackHeight / 2,
        round,
      ),
      Paint()..color = _trackRest,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        left,
        centre - _trackHeight / 2,
        math.max(left, thumb),
        centre + _trackHeight / 2,
        round,
      ),
      Paint()..color = _trackFill,
    );
    canvas.drawCircle(
      Offset(thumb, centre),
      _thumbRadius,
      Paint()..color = _trackFill,
    );
  }

  @override
  bool shouldRepaint(_TrackPainter oldDelegate) =>
      oldDelegate.fraction != fraction;
}

class _Rise extends StatefulWidget {
  const _Rise({required this.rises, required this.child});

  final bool rises;
  final Widget child;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _headingDelay + _headingRise,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.rises || MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
    } else if (_clock.isDismissed) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  double get _progress {
    final int delay = _headingDelay.inMicroseconds;
    final int rise = _headingRise.inMicroseconds;
    final double elapsed = _clock.value * (delay + rise);
    return ((elapsed - delay) / rise).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _clock,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double eased = Curves.ease.transform(_progress);
        return Opacity(
          opacity: eased,
          alwaysIncludeSemantics: true,
          child: Transform.translate(
            offset: Offset(0, _riseDistance * (1 - eased)),
            child: child,
          ),
        );
      },
    );
  }
}

class _FadeIn extends StatefulWidget {
  const _FadeIn({required this.child});

  final Widget child;

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _captionFade,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.value = 1;
    } else if (_clock.isDismissed) {
      _clock.forward();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _clock,
      alwaysIncludeSemantics: true,
      child: widget.child,
    );
  }
}
