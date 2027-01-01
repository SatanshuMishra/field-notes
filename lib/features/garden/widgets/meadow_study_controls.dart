import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/format/clock_format.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/icons/glyph_cross_fade.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/garden/model/meadow_year_replay.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/garden_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_dock_fit.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/today/today_date.dart';

const int meadowDayMinutes = 24 * 60;
const int meadowHourStepMinutes = 3;
const int meadowLatestHourMinutes = meadowDayMinutes - meadowHourStepMinutes;
const Duration meadowDayPlayerTick = Duration(milliseconds: 50);
const Duration meadowReplayDuration = Duration(seconds: 13);
const String meadowReplayLabel = 'Replay the year';
const String meadowPlantingLabel = 'Replaying the year';
const ValueKey<String> meadowHourSliderKey = ValueKey<String>(
  'meadow-hour-slider',
);
const ValueKey<String> meadowGrowthSliderKey = ValueKey<String>(
  'meadow-growth-slider',
);
const ValueKey<String> meadowStudyPanelKey = ValueKey<String>(
  'meadow-study-panel',
);
const ValueKey<String> meadowReplayKey = ValueKey<String>('meadow-replay');
const ValueKey<String> meadowStudyPlayKey = ValueKey<String>(
  'meadow-study-play',
);

const double _phoneSliderReach = 48;
const double _phoneTrack = 32;
const double _deskTrack = 22;
const double _trackThickness = 4;
const double _phoneHandleRadius = 8;
const double _deskHandleRadius = 7;
const BorderRadius _sliderFocusRadius = BorderRadius.all(Radius.circular(9));
const List<int> _widestClockMinutes = <int>[600, 720, 1200, 1320];
const List<int> _widestDayMonths = <int>[9, 11, 12];
const Color _handleEdge = Color.fromRGBO(20, 14, 8, 0.35);

String _growthLabel(int year, int daysInYear, int growthPoint) {
  if (growthPoint >= daysInYear) {
    return 'Dec 31';
  }
  return shortMonthDayLabel(DateTime(year, 1, math.max(1, growthPoint)));
}

int _minutesOf(DateTime instant) {
  final DateTime local = instant.toLocal();
  return local.hour * 60 + local.minute;
}

class MeadowDayPlayer {
  MeadowDayPlayer({required TickerProvider vsync, required this.onHour}) {
    _ticker = vsync.createTicker(_tick);
  }

  final ValueChanged<int?> onHour;
  late final Ticker _ticker;
  int _from = 0;
  int _steps = 0;

  bool get playing => _ticker.isActive;

  void play(int fromMinutes) {
    _ticker.stop();
    _from = fromMinutes % meadowDayMinutes;
    _steps = 0;
    _ticker.start();
    onHour(_from);
  }

  void pause() => _ticker.stop();

  void toggle(int fromMinutes) {
    if (playing) {
      pause();
    } else {
      play(fromMinutes);
    }
  }

  void now() {
    pause();
    onHour(null);
  }

  void _tick(Duration elapsed) {
    final int steps =
        elapsed.inMicroseconds ~/ meadowDayPlayerTick.inMicroseconds;
    if (steps == _steps) {
      return;
    }
    _steps = steps;
    onHour((_from + steps * meadowHourStepMinutes) % meadowDayMinutes);
  }

  void dispose() => _ticker.dispose();
}

@immutable
class MeadowStudyParts {
  const MeadowStudyParts({
    required this.panel,
    required this.play,
    required this.replay,
    required this.replayProbe,
    required this.playing,
    required this.planting,
  });

  final Widget panel;
  final Widget play;
  final Widget replay;
  final Widget replayProbe;
  final bool playing;
  final bool planting;
}

class MeadowStudyControls extends StatefulWidget {
  const MeadowStudyControls({
    super.key,
    required this.compact,
    required this.hourMinutes,
    required this.onHour,
    required this.limit,
    required this.daysInYear,
    required this.year,
    required this.growthPoint,
    required this.onGrowth,
    required this.moment,
    required this.builder,
  });

  final bool compact;
  final int? hourMinutes;
  final ValueChanged<int?> onHour;
  final int limit;
  final int daysInYear;
  final int year;
  final int growthPoint;
  final void Function(int growthPoint, bool growAnimated) onGrowth;
  final SkyMoment moment;
  final Widget Function(BuildContext context, MeadowStudyParts parts) builder;

  @override
  State<MeadowStudyControls> createState() => _MeadowStudyControlsState();
}

class _MeadowStudyControlsState extends State<MeadowStudyControls>
    with TickerProviderStateMixin {
  late final MeadowDayPlayer _player;
  late final MeadowYearReplay _replay;
  bool _planting = false;

  @override
  void initState() {
    super.initState();
    _player = MeadowDayPlayer(vsync: this, onHour: _reportHour);
    _replay = MeadowYearReplay(
      vsync: this,
      duration: meadowReplayDuration,
      onGrowth: _reportReplay,
    );
  }

  @override
  void didUpdateWidget(MeadowStudyControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year) {
      _stopReplay();
      _player.pause();
    }
  }

  @override
  void dispose() {
    _replay.dispose();
    _player.dispose();
    super.dispose();
  }

  void _reportHour(int? minutes) => widget.onHour(minutes);

  int get _shownMinutes =>
      widget.hourMinutes ?? _minutesOf(widget.moment.instant);

  void _onHourSlider(int minutes) {
    if (_player.playing) {
      setState(_player.pause);
    }
    widget.onHour(minutes);
  }

  void _togglePlay() {
    setState(() => _player.toggle(_shownMinutes));
  }

  void _onGrowthSlider(int point) {
    if (_planting) {
      setState(_stopReplay);
    }
    widget.onGrowth(point, true);
  }

  void _stopReplay() {
    _replay.stop();
    _planting = false;
  }

  void _startReplay() => _replay.start(
    limit: widget.limit,
    reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
  );

  void _reportReplay(int point, bool animated) {
    final bool planting = _replay.playing;
    if (planting != _planting) {
      setState(() => _planting = planting);
    }
    widget.onGrowth(point, animated);
  }

  String _describeMinutes(int minutes) => formatClock(
    context,
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
  );

  List<String> _widestSliderValues() => <String>[
    for (final int minutes in _widestClockMinutes) _describeMinutes(minutes),
    for (final int month in _widestDayMonths)
      shortMonthDayLabel(DateTime(widget.year, month, 30)),
  ];

  @override
  Widget build(BuildContext context) {
    final bool compact = widget.compact;
    final int limit = math.max(1, widget.limit);
    final String clock = gardenClockLabel(
      context,
      SkyMoment(instant: widget.moment.instant),
    );
    final String grown = _growthLabel(
      widget.year,
      widget.daysInYear,
      widget.growthPoint,
    );
    final Widget hourSlider = _MeadowSlider(
      key: meadowHourSliderKey,
      label: 'Time of day',
      compact: compact,
      value: _shownMinutes,
      min: 0,
      max: meadowLatestHourMinutes,
      step: meadowHourStepMinutes,
      describe: _describeMinutes,
      onChanged: _onHourSlider,
    );
    final Widget growthSlider = _MeadowSlider(
      key: meadowGrowthSliderKey,
      label: 'Grown through',
      compact: compact,
      value: widget.growthPoint,
      min: 1,
      max: limit,
      step: 1,
      describe: (int point) =>
          _growthLabel(widget.year, widget.daysInYear, point),
      onChanged: _onGrowthSlider,
    );
    final bool playing = _player.playing;
    final String replayText = _planting
        ? meadowPlantingLabel
        : meadowReplayLabel;
    final double plantedShare = _planting ? widget.growthPoint / limit : 0;
    Widget sliderRows({required bool stacked}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _SliderRow(
          compact: compact,
          stacked: stacked,
          label: 'Time of day',
          slider: hourSlider,
          value: clock,
        ),
        if (!compact) const SizedBox(height: 8),
        _SliderRow(
          compact: compact,
          stacked: stacked,
          label: 'Grown through',
          slider: growthSlider,
          value: grown,
        ),
      ],
    );
    final Widget panel = GlassSurface(
      key: meadowStudyPanelKey,
      tone: GlassTone.scene,
      borderRadius: BorderRadius.all(Radius.circular(compact ? 14 : 20)),
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 2)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: compact
          ? MeadowDockFitBuilder(
              items: <MeadowDockItem>[
                MeadowDockItem(
                  forms: <Widget>[
                    _SliderRowProbe(values: _widestSliderValues()),
                    const SizedBox.shrink(),
                  ],
                ),
              ],
              builder: (
                BuildContext context,
                BoxConstraints constraints,
                MeadowDockFit fit,
              ) => sliderRows(stacked: fit.formOf(0) != 0),
            )
          : sliderRows(stacked: false),
    );
    final Widget play = MeadowDockPill(
      key: meadowStudyPlayKey,
      label: playing ? meadowPauseLabel : meadowPlayTheDayLabel,
      glyph: playing ? MeadowPlayGlyph.pause : MeadowPlayGlyph.play,
      onPressed: _togglePlay,
    );
    Widget replayButton({Key? key}) => compact
        ? _PhoneReplayButton(
            pressableKey: key,
            label: replayText,
            planting: _planting,
            progress: plantedShare,
            onPressed: _startReplay,
          )
        : MeadowDockPill(
            key: key,
            label: replayText,
            glyph: _planting
                ? MeadowPlayGlyph.planting
                : MeadowPlayGlyph.replay,
            progress: plantedShare,
            filled: true,
            onPressed: _startReplay,
          );
    return widget.builder(
      context,
      MeadowStudyParts(
        panel: MeadowChromeBlock(child: panel),
        play: play,
        replay: replayButton(key: meadowReplayKey),
        replayProbe: replayButton(),
        playing: playing,
        planting: _planting,
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.compact,
    required this.stacked,
    required this.label,
    required this.slider,
    required this.value,
  });

  final bool compact;
  final bool stacked;
  final String label;
  final Widget slider;
  final String value;

  @override
  Widget build(BuildContext context) {
    final SizedBox gap = SizedBox(width: _sliderRowGap(compact: compact));
    final Widget name = ExcludeSemantics(
      child: Text(label, style: meadowSans(compact ? 11 : 12, opacity: 0.85)),
    );
    final Widget reading = _SliderValue(compact: compact, value: value);
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: name),
              gap,
              reading,
            ],
          ),
          slider,
        ],
      );
    }
    return Row(
      children: <Widget>[
        SizedBox(
          width: _sliderLabelWidth(context, compact: compact),
          child: name,
        ),
        gap,
        Expanded(child: slider),
        gap,
        reading,
      ],
    );
  }
}

class _SliderRowProbe extends StatelessWidget {
  const _SliderRowProbe({required this.values});

  final List<String> values;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      SizedBox(
        width:
            _sliderLabelWidth(context, compact: true) +
            2 * _sliderRowGap(compact: true),
      ),
      Stack(
        children: <Widget>[
          for (final String value in values)
            _SliderValue(compact: true, value: value),
        ],
      ),
    ],
  );
}

class _SliderValue extends StatelessWidget {
  const _SliderValue({required this.compact, required this.value});

  final bool compact;
  final String value;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minWidth: compact ? 54 : 64),
    child: ExcludeSemantics(
      child: Text(
        value,
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.right,
        style: meadowSans(compact ? 12 : 13),
      ),
    ),
  );
}

double _sliderRowGap({required bool compact}) => compact ? 10 : 12;

double _sliderLabelWidth(BuildContext context, {required bool compact}) =>
    MediaQuery.textScalerOf(context)
        .scale(compact ? _phoneLabelWidth : _deskLabelWidth);

const double _phoneLabelWidth = 84;
const double _deskLabelWidth = 96;
const double _phoneRingInset = 7;
const double _phoneReplayGlyph = 17;
const BorderRadius _phoneReplayRadius = BorderRadius.all(
  Radius.circular(meadowPhoneControlHeight / 2),
);

class _PhoneReplayButton extends StatefulWidget {
  const _PhoneReplayButton({
    required this.pressableKey,
    required this.label,
    required this.planting,
    required this.progress,
    required this.onPressed,
  });

  final Key? pressableKey;
  final String label;
  final bool planting;
  final double progress;
  final VoidCallback onPressed;

  @override
  State<_PhoneReplayButton> createState() => _PhoneReplayButtonState();
}

class _PhoneReplayButtonState extends State<_PhoneReplayButton> {
  final FocusNode _focus = FocusNode(debugLabel: 'meadow replay button');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: <Widget>[
        _button(context),
        Positioned.fill(
          child: MeadowFocusHalo(
            focusNode: _focus,
            borderRadius: _phoneReplayRadius,
          ),
        ),
      ],
    );
  }

  Widget _button(BuildContext context) {
    final bool planting = widget.planting;
    final double progress = widget.progress;
    final MeadowPlayGlyph glyph = planting
        ? MeadowPlayGlyph.planting
        : MeadowPlayGlyph.replay;
    return Pressable(
      key: widget.pressableKey,
      label: widget.label,
      iconOnly: true,
      onPressed: widget.onPressed,
      focusNode: _focus,
      surface: FocusRingSurface.dark,
      shape: HoverShape.circle,
      borderRadius: _phoneReplayRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.coral,
          shape: BoxShape.circle,
          border: Border.all(
            color: context.colors.line,
            width: Shapes.outlineWidth,
          ),
        ),
        child: HoverFill(
          surface: FocusRingSurface.dark,
          hovered: hovered,
          borderRadius: _phoneReplayRadius,
          shape: HoverShape.circle,
          child: SizedBox.square(
            dimension: meadowPhoneControlHeight,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                if (planting)
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(_phoneRingInset),
                      child: CustomPaint(
                        painter: MeadowRingPainter(
                          progress: progress,
                          color: Palette.onAccent,
                        ),
                      ),
                    ),
                  ),
                GlyphCrossFade(
                  child: CustomPaint(
                    key: ValueKey<MeadowPlayGlyph>(glyph),
                    size: const Size.square(_phoneReplayGlyph),
                    painter: MeadowPlayGlyphPainter(
                      glyph: glyph,
                      color: Palette.onAccent,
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
}

class _NudgeIntent extends Intent {
  const _NudgeIntent(this.steps);

  final int steps;
}

class _EdgeIntent extends Intent {
  const _EdgeIntent(this.toEnd);

  final bool toEnd;
}

const Map<ShortcutActivator, Intent> _sliderShortcuts =
    <ShortcutActivator, Intent>{
      SingleActivator(LogicalKeyboardKey.arrowRight): _NudgeIntent(1),
      SingleActivator(LogicalKeyboardKey.arrowLeft): _NudgeIntent(-1),
      SingleActivator(LogicalKeyboardKey.arrowUp): _NudgeIntent(1),
      SingleActivator(LogicalKeyboardKey.arrowDown): _NudgeIntent(-1),
      SingleActivator(LogicalKeyboardKey.home): _EdgeIntent(false),
      SingleActivator(LogicalKeyboardKey.end): _EdgeIntent(true),
    };

final Set<LogicalKeyboardKey> _activationKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
  LogicalKeyboardKey.space,
};

KeyEventResult _leaveActivationKeys(FocusNode node, KeyEvent event) =>
    _activationKeys.contains(event.logicalKey)
    ? KeyEventResult.skipRemainingHandlers
    : KeyEventResult.ignored;

class _MeadowSlider extends StatefulWidget {
  const _MeadowSlider({
    super.key,
    required this.label,
    required this.compact,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.describe,
    required this.onChanged,
  });

  final String label;
  final bool compact;
  final int value;
  final int min;
  final int max;
  final int step;
  final String Function(int value) describe;
  final ValueChanged<int> onChanged;

  @override
  State<_MeadowSlider> createState() => _MeadowSliderState();
}

class _MeadowSliderState extends State<_MeadowSlider> {
  late final FocusNode _focus = FocusNode(onKeyEvent: _leaveActivationKeys)
    ..addListener(_focusChanged);

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _focusChanged() => setState(() {});

  int get _current => widget.value.clamp(widget.min, widget.max);

  double get _fraction => widget.max <= widget.min
      ? 0
      : (_current - widget.min) / (widget.max - widget.min);

  double get _handle => widget.compact ? _phoneHandleRadius : _deskHandleRadius;

  void _set(int next) {
    final int min = widget.min;
    final int snapped =
        (min + ((next - min) / widget.step).round() * widget.step).clamp(
          min,
          widget.max,
        );
    if (snapped != widget.value) {
      widget.onChanged(snapped);
    }
  }

  void _seek(double dx, double width) {
    final double span = width - _handle * 2;
    if (!span.isFinite || span <= 0) {
      return;
    }
    final double fraction = ((dx - _handle) / span).clamp(0.0, 1.0);
    _set(widget.min + ((widget.max - widget.min) * fraction).round());
  }

  @override
  Widget build(BuildContext context) {
    final bool compact = widget.compact;
    final int current = _current;
    final int step = widget.step;
    final int up = math.min(widget.max, current + step);
    final int down = math.max(widget.min, current - step);
    return Shortcuts(
      shortcuts: _sliderShortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          _NudgeIntent: CallbackAction<_NudgeIntent>(
            onInvoke: (_NudgeIntent intent) {
              _set(current + intent.steps * step);
              return null;
            },
          ),
          _EdgeIntent: CallbackAction<_EdgeIntent>(
            onInvoke: (_EdgeIntent intent) {
              _set(intent.toEnd ? widget.max : widget.min);
              return null;
            },
          ),
        },
        child: Semantics(
          container: true,
          slider: true,
          focusable: true,
          focused: _focus.hasFocus,
          label: widget.label,
          value: widget.describe(current),
          increasedValue: widget.describe(up),
          decreasedValue: widget.describe(down),
          onIncrease: () => _set(up),
          onDecrease: () => _set(down),
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (DragStartDetails details) =>
                    _seek(details.localPosition.dx, width),
                onHorizontalDragUpdate: (DragUpdateDetails details) =>
                    _seek(details.localPosition.dx, width),
                child: ExcludeSemantics(
                  child: Pressable(
                    label: widget.label,
                    focusNode: _focus,
                    onPressedAt: (Offset at) => _seek(at.dx, width),
                    surface: FocusRingSurface.dark,
                    borderRadius: _sliderFocusRadius,
                    child: SizedBox(
                      height: compact ? _phoneSliderReach : _deskTrack,
                      width: width,
                      child: Center(
                        child: SizedBox(
                          height: compact ? _phoneTrack : _deskTrack,
                          width: width,
                          child: CustomPaint(
                            painter: _SliderPainter(
                              fraction: _fraction,
                              handleRadius: _handle,
                            ),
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

class _SliderPainter extends CustomPainter {
  const _SliderPainter({required this.fraction, required this.handleRadius});

  final double fraction;
  final double handleRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final double left = handleRadius;
    final double right = size.width - handleRadius;
    if (right <= left) {
      return;
    }
    final double centerY = size.height / 2;
    const Radius round = Radius.circular(_trackThickness / 2);
    final RRect track = RRect.fromLTRBR(
      left,
      centerY - _trackThickness / 2,
      right,
      centerY + _trackThickness / 2,
      round,
    );
    canvas.drawRRect(track, Paint()..color = meadowCreamAt(0.3));
    final double filled = (right - left) * fraction.clamp(0.0, 1.0);
    if (filled > 0) {
      canvas.drawRRect(
        RRect.fromLTRBR(left, track.top, left + filled, track.bottom, round),
        Paint()..color = meadowGold,
      );
    }
    final Offset handle = Offset(left + filled, centerY);
    canvas.drawCircle(handle, handleRadius, Paint()..color = meadowGold);
    canvas.drawCircle(
      handle,
      handleRadius,
      Paint()
        ..color = _handleEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_SliderPainter oldDelegate) =>
      fraction != oldDelegate.fraction ||
      handleRadius != oldDelegate.handleRadius;
}
