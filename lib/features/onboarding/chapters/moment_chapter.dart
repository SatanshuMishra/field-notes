import 'dart:math' as math;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/onboarding/chapters/garden_scene.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_frame.dart';
import 'package:field_notes/features/onboarding/onboarding_swipe.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String _kicker = 'a moment';
const String _title = 'Write a little about today.';
const String momentPlaceholder = 'Start writing…';
const String _todayMark = 'today';
const String momentEncouragement = 'There’s no wrong way to say it.';
const String momentSaveError =
    'Couldn’t save this line. Keep typing to try again.';

const Key momentFieldKey = ValueKey<String>('moment-field');
const Key momentDateKey = ValueKey<String>('moment-date');
const Key momentHeadingKey = ValueKey<String>('moment-heading');
const Key momentSaveErrorKey = ValueKey<String>('moment-save-error');

const Duration _headingRise = Duration(milliseconds: 500);
const Duration _fieldRise = Duration(milliseconds: 500);
const Duration _fieldDelay = Duration(milliseconds: 100);
const double _riseDistance = 14;

const double _roomyHeight = 680;
const double _phoneHeadingRoom = 460;
const double _fieldMaxWidth = 690;
const double _fieldFade = 28;
const double _encouragementBottom = 80;
const double _sidebarSide = 40;
const double _phoneSide = 20;
const int _leastLines = 1;
const int _scrollLines = 4;
const double _errorGap = 8;
const double _errorSize = 14;
const double _errorLine = 20;

final RegExp _word = RegExp(r'\S+');

const List<String> _weekdays = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _months = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String momentDateLabel(DateTime at, {required bool long}) {
  final String weekday = _weekdays[at.weekday - 1];
  final String month = _months[at.month - 1];
  return long
      ? '$weekday, $month ${at.day}'
      : '${weekday.substring(0, 3)}, ${month.substring(0, 3)} ${at.day}';
}

int momentWordCount(String text) => _word.allMatches(text).length;

String momentWordLabel(int count) => count == 1 ? '1 word' : '$count words';

@immutable
class _MomentMetrics {
  const _MomentMetrics({
    required this.side,
    required this.top,
    required this.kickerSize,
    required this.titleSize,
    required this.dateGap,
    required this.markSize,
    required this.dateSize,
    required this.fieldGap,
    required this.fieldSize,
    required this.fieldLine,
    required this.gardenGap,
    required this.centred,
    required this.longDate,
  });

  static const _MomentMetrics roomy = _MomentMetrics(
    side: _sidebarSide,
    top: onboardingTitleTop,
    kickerSize: 21,
    titleSize: 44,
    dateGap: 26,
    markSize: 19,
    dateSize: 14,
    fieldGap: 34,
    fieldSize: 21,
    fieldLine: 32,
    gardenGap: 22,
    centred: true,
    longDate: true,
  );

  static const _MomentMetrics compact = _MomentMetrics(
    side: _sidebarSide,
    top: 40,
    kickerSize: 18,
    titleSize: 34,
    dateGap: 16,
    markSize: 18,
    dateSize: 14,
    fieldGap: 14,
    fieldSize: 20,
    fieldLine: 32,
    gardenGap: 18,
    centred: true,
    longDate: true,
  );

  static const _MomentMetrics phone = _MomentMetrics(
    side: _phoneSide,
    top: onboardingPhoneTitleTop,
    kickerSize: 16,
    titleSize: 26,
    dateGap: 20,
    markSize: 17,
    dateSize: 13.5,
    fieldGap: 10,
    fieldSize: 18,
    fieldLine: 28,
    gardenGap: 12,
    centred: false,
    longDate: false,
  );

  static _MomentMetrics of(ShellLayout layout, double height) =>
      switch (layout) {
        ShellLayout.sidebar when height < _roomyHeight => compact,
        ShellLayout.sidebar => roomy,
        ShellLayout.bottomBar => phone,
      };

  final double side;
  final double top;
  final double kickerSize;
  final double titleSize;
  final double dateGap;
  final double markSize;
  final double dateSize;
  final double fieldGap;
  final double fieldSize;
  final double fieldLine;
  final double gardenGap;
  final bool centred;
  final bool longDate;
}

typedef MomentFit = ({double fieldHeight, double stepBack, bool scrolls});

MomentFit momentFit({
  required double contentHeight,
  required double room,
  required double line,
  required GardenStepBack garden,
}) {
  final double reachAtRest = garden.hillTop + garden.flowerReach;
  final double gainPerStep = garden.drop + garden.flowerReach * garden.shrink;
  double capAt(double step) => room - reachAtRest + gainPerStep * step;
  final double needed = math.max(contentHeight, line * _leastLines);
  final double atBack = capAt(1);
  final double want = math.max(
    math.min(needed, atBack),
    math.min(needed, line * _scrollLines),
  );
  final double step = gainPerStep <= 0
      ? 0
      : ((want - capAt(0)) / gainPerStep).clamp(0.0, gardenMostStepBack);
  final double cap = math.max(line, capAt(step));
  return (
    fieldHeight: math.min(needed, cap),
    stepBack: step,
    scrolls: needed > cap + 0.5,
  );
}

String _noteOf(OnboardingFlow flow) => switch (flow) {
  OnboardingFlowRunning(:final OnboardingDraft draft) => draft.noteText,
  OnboardingFlowHidden() || OnboardingFlowMap() => '',
};

class MomentChapter extends ConsumerStatefulWidget {
  const MomentChapter({super.key, required this.layout, this.gardenStepBack});

  final ShellLayout layout;
  final ValueNotifier<double>? gardenStepBack;

  @override
  ConsumerState<MomentChapter> createState() => _MomentChapterState();
}

class _MomentChapterState extends ConsumerState<MomentChapter> {
  late final DateTime _openedAt = ref.read(todayClockProvider)();
  late final TextEditingController _note = TextEditingController(
    text: _noteOf(ref.read(onboardingControllerProvider)),
  );
  final FocusNode _focus = FocusNode(debugLabel: 'moment-field');
  final ScrollController _scroll = ScrollController();
  double _stepBack = double.nan;
  double _fieldHeight = double.nan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        _focus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    _note.dispose();
    super.dispose();
  }

  void _follow(OnboardingFlow? previous, OnboardingFlow next) {
    if (next is! OnboardingFlowRunning) {
      return;
    }
    final String text = next.draft.noteText;
    if (text != _note.text) {
      _note.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  void _publish(double stepBack) {
    if ((stepBack - _stepBack).abs() < 0.001) {
      return;
    }
    _stepBack = stepBack;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final ValueNotifier<double>? notifier = widget.gardenStepBack;
      if (mounted && notifier != null) {
        notifier.value = _stepBack;
      }
    });
  }

  void _keepCaretInView(double fieldHeight) {
    if ((fieldHeight - _fieldHeight).abs() < 0.5) {
      return;
    }
    _fieldHeight = fieldHeight;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted || !_focus.hasFocus || !_scroll.hasClients) {
        return;
      }
      final TextSelection selection = _note.selection;
      if (selection.isCollapsed &&
          selection.extentOffset == _note.text.length) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<OnboardingFlow>(onboardingControllerProvider, _follow);
    final OnboardingFlow flow = ref.watch(onboardingControllerProvider);
    if (flow is! OnboardingFlowRunning) {
      return const SizedBox.expand();
    }
    final ShellLayout layout = widget.layout;
    final bool phone = layout == ShellLayout.bottomBar;
    final MediaQueryData media = MediaQuery.of(context);
    final double keyboard = phone
        ? math.max(media.viewInsets.bottom, media.viewPadding.bottom)
        : 0;
    final double statusTop = phone ? media.padding.top : 0;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double visible = constraints.maxHeight - keyboard;
        final _MomentMetrics metrics = _MomentMetrics.of(layout, visible);
        final bool showsHeading = !phone || visible >= _phoneHeadingRoom;
        final bool failed = flow.draft.noteSave == NoteSaveState.failed;
        final ValueChanged<String> onChanged = ref
            .read(onboardingControllerProvider.notifier)
            .setNote;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.only(
                top: statusTop + metrics.top,
                bottom: keyboard,
              ),
              child: Column(
                crossAxisAlignment: metrics.centred
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (showsHeading) ...<Widget>[
                    _Rise(
                      duration: _headingRise,
                      delay: Duration.zero,
                      child: _MomentHeading(metrics: metrics),
                    ),
                    SizedBox(height: metrics.dateGap),
                  ],
                  _DateLine(metrics: metrics, at: _openedAt),
                  SizedBox(height: metrics.fieldGap),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints room) =>
                          _fieldArea(
                            context,
                            metrics: metrics,
                            room: room,
                            garden: gardenStepBackOf(
                              layout,
                              height: constraints.maxHeight,
                            ),
                            onChanged: onChanged,
                            failed: failed,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            if (!phone)
              Positioned(
                left: 0,
                right: 0,
                bottom: _encouragementBottom,
                child: ExcludeSemantics(
                  child: Text(
                    momentEncouragement,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: TypographyTokens.accent,
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                      color: Palette.creamOnSoil,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  TextStyle _fieldStyle(BuildContext context, _MomentMetrics metrics) =>
      TextStyle(
        fontFamily: TypographyTokens.serif,
        fontSize: metrics.fieldSize,
        fontWeight: FontWeight.w400,
        height: metrics.fieldLine / metrics.fieldSize,
        leadingDistribution: TextLeadingDistribution.even,
        color: context.colors.ink,
      );

  Widget _fieldArea(
    BuildContext context, {
    required _MomentMetrics metrics,
    required BoxConstraints room,
    required GardenStepBack garden,
    required ValueChanged<String> onChanged,
    required bool failed,
  }) {
    final double width = math.max(
      0,
      math.min(_fieldMaxWidth, room.maxWidth - metrics.side * 2),
    );
    final TextStyle style = _fieldStyle(context, metrics);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final double line =
        scaler.scale(metrics.fieldSize) * metrics.fieldLine / metrics.fieldSize;
    final TextPainter measure = TextPainter(
      text: TextSpan(text: '${_note.text}\u200B', style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout(maxWidth: math.max(1, width - 4));
    final double content = measure.height;
    measure.dispose();
    final double errorRoom = failed
        ? _errorGap + scaler.scale(_errorSize) * _errorLine / _errorSize
        : 0;
    final MomentFit fit = momentFit(
      contentHeight: content,
      room: room.maxHeight - metrics.gardenGap - errorRoom,
      line: line,
      garden: garden,
    );
    _publish(fit.stepBack);
    _keepCaretInView(fit.fieldHeight);
    final Widget field = NoSwipe(
      child: TextField(
        key: momentFieldKey,
        controller: _note,
        focusNode: _focus,
        scrollController: _scroll,
        onChanged: onChanged,
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.sentences,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        cursorColor: context.colors.accentInk,
        style: style,
        decoration: InputDecoration.collapsed(
          hintText: momentPlaceholder,
          hintStyle: style.copyWith(
            fontStyle: FontStyle.italic,
            color: context.colors.inkSoft,
          ),
        ),
      ),
    );
    return Align(
      alignment: Alignment.topCenter,
      child: _Rise(
        duration: _fieldRise,
        delay: _fieldDelay,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: width,
              height: fit.fieldHeight,
              child: fit.scrolls ? _TopFade(child: field) : field,
            ),
            if (failed) ...<Widget>[
              const SizedBox(height: _errorGap),
              SizedBox(
                width: width,
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    momentSaveError,
                    key: momentSaveErrorKey,
                    style: TextStyle(
                      fontFamily: TypographyTokens.sans,
                      fontSize: _errorSize,
                      fontWeight: FontWeight.w500,
                      height: _errorLine / _errorSize,
                      color: context.colors.dangerInk,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TopFade extends StatelessWidget {
  const _TopFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const <Color>[Color(0x55000000), Color(0xFF000000)],
        stops: <double>[
          0,
          math.min(1, _fieldFade / math.max(1, bounds.height)),
        ],
      ).createShader(bounds),
      child: child,
    );
  }
}

class _MomentHeading extends StatelessWidget {
  const _MomentHeading({required this.metrics});

  final _MomentMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final TextAlign align = metrics.centred
        ? TextAlign.center
        : TextAlign.start;
    return Padding(
      key: momentHeadingKey,
      padding: EdgeInsets.symmetric(horizontal: metrics.side),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: metrics.centred
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _kicker,
            textAlign: align,
            style: TextStyle(
              fontFamily: TypographyTokens.accent,
              fontSize: metrics.kickerSize,
              fontWeight: FontWeight.w600,
              height: 1,
              color: colors.accentInk,
            ),
          ),
          Semantics(
            header: true,
            child: Text(
              _title,
              textAlign: align,
              style: TextStyle(
                fontFamily: TypographyTokens.serif,
                fontSize: metrics.titleSize,
                fontWeight: FontWeight.w500,
                height: 1.05,
                color: colors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateLine extends StatelessWidget {
  const _DateLine({required this.metrics, required this.at});

  final _MomentMetrics metrics;
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final String date = momentDateLabel(at, long: metrics.longDate);
    return Padding(
      key: momentDateKey,
      padding: EdgeInsets.symmetric(horizontal: metrics.side),
      child: Semantics(
        label: 'Today, $date',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: metrics.centred ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Text(
              _todayMark,
              style: TextStyle(
                fontFamily: TypographyTokens.accent,
                fontSize: metrics.markSize,
                fontWeight: FontWeight.w700,
                height: 1,
                color: colors.accentInk,
              ),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                date,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TypographyTokens.sans,
                  fontSize: metrics.dateSize,
                  fontWeight: FontWeight.w500,
                  color: colors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Rise extends StatefulWidget {
  const _Rise({
    required this.duration,
    required this.delay,
    required this.child,
  });

  final Duration duration;
  final Duration delay;
  final Widget child;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: widget.delay + widget.duration,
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

  double get _progress {
    final int delay = widget.delay.inMicroseconds;
    final int duration = widget.duration.inMicroseconds;
    final double elapsed = _clock.value * (delay + duration);
    return duration == 0 ? 1 : ((elapsed - delay) / duration).clamp(0.0, 1.0);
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
