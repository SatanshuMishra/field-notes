import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/shell/window_chrome.dart';
import 'package:field_notes/app/shell/windows_caption_buttons.dart';
import 'package:field_notes/design/feedback/toast.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/focus/keyboard_focus_builder.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/motion/motion_tokens.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/icon_sticker_button.dart';
import 'package:field_notes/domain/platform/desktop_platform.dart';
import 'package:field_notes/features/capture/audio/hearing_status_line.dart';
import 'package:field_notes/features/capture/core/capture_day_line.dart';
import 'package:field_notes/features/calendar/model/calendar_month.dart'
    show monthName, weekdayNames;
import 'package:field_notes/features/capture/core/night_sky.dart';
import 'package:field_notes/features/entry_cards/cards/video_controls_overlay.dart'
    show canAutoHideVideoControls, videoControlsVisible;
import 'package:field_notes/features/entry_cards/util/duration_format.dart';
import 'package:field_notes/state/repository_providers.dart';

import 'recorder_chrome.dart';
import 'recorder_glass_button.dart';
import 'recorder_inks.dart';
import 'let_go_panel.dart' show letGoConfirmLabel;
import 'recorder_status_line.dart';
import 'stage_phase.dart';

enum RecorderArrangement { voice, video }

const Key recorderLeaveKey = ValueKey<String>('recorder-leave');
const Key recorderTopBandKey = ValueKey<String>('recorder-top-band');
const Key recorderNameFieldKey = ValueKey<String>('recorder-name-field');
const Key recorderNameSaveKey = ValueKey<String>('recorder-name-save');
const Key recorderNameRuleKey = ValueKey<String>('recorder-name-rule');
const Key recorderNameMetaKey = ValueKey<String>('recorder-name-meta');
const Key recorderNameErrorKey = ValueKey<String>('recorder-name-error');

const String recorderLeaveLabel = 'Leave';
const String recorderNameLabel = 'Name';
const String recorderNameSaveLabel = 'Save';
const String recorderNameSaveAnywayLabel = 'Save anyway';
const String recorderLetGoFailedMessage =
    'Could not let this one go. Please try again.';
const Key recorderNameLetGoKey = ValueKey<String>('recorder-name-let-go');
const double _silentNoteGap = 18;
const double _letGoMinHeight = 48;
const double _letGoTextSize = 15;
const EdgeInsets _letGoPadding = EdgeInsets.symmetric(horizontal: 14);
const double _footStackGap = 8;
const BorderRadius _letGoRadius = BorderRadius.all(Radius.circular(24));
const String recorderTitleFailedMessage =
    'Could not save your title. Try again.';

const Color recorderStageColor = Palette.mediaGround;

const double _minTapTarget = 48;
const double _bandHeight = _minTapTarget;
const double _sidebarBandInset = 18;
const double _bottomBarBandInset = 8;
const double _bottomBarBandTop = 4;
const double _dayLineShare = 0.5;
const double _dayLineGap = 6;
const double _sidebarLeadSize = 17;
const double _bottomBarLeadSize = 15;
const double _sidebarChromeSize = 12;
const double _bottomBarChromeSize = 10;
const double _sidebarLeaveGlyph = 15;
const double _bottomBarLeaveGlyph = 18;
const double _glassLeaveGlyph = 15;
const BorderRadius _leaveRadius = BorderRadius.all(
  Radius.circular(_minTapTarget / 2),
);
const double _disabledOpacity = 0.5;

const double _voiceQuestionGapSidebar = 18;
const double _voiceQuestionGapBottomBar = 22;
const double _videoQuestionGapSidebar = 34;
const double _videoQuestionGapBottomBar = 10;
const double _sidebarQuestionMaxWidth = 720;
const double _sidebarQuestionGutter = 40;
const double _bottomBarQuestionGutter = 26;
const double _sidebarStatusGutter = 30;
const double _bottomBarStatusGutter = 28;
const double _videoStatusGutter = 20;

const double _voiceActionsHeight = 118;
const double _videoActionsHeightSidebar = 128;
const double _videoActionsHeightBottomBar = 124;
const double _sidebarActionsGutter = 18;
const double _bottomBarActionsGutter = 16;
const double _voiceActionsFootBottomBar = 26;
const double _videoActionsFootSidebar = 10;
const double _videoActionsFootBottomBar = 22;

const Color _titleShadow = Color(0xB80E0B09);
const Offset _titleShadowOffset = Offset(0, 1);
const double _titleShadowBlur = 10;
const double _nameMaxWidth = 460;
const double _sidebarNameSize = 30;
const double _bottomBarNameSize = 26;
const double _nameLeading = 1.16;
const int _nameMaxLines = 3;
const double _nameUnderRule = 4;
const double _nameRingOutset = 4;
const BorderRadius _nameRingRadius = BorderRadius.all(Radius.circular(8));
const double _sidebarKeptGap = 6;
const double _bottomBarKeptGap = 4;
const double _sidebarRuleWidth = 420;
const double _ruleHeight = 7;
const double _ruleBaseline = 3.2;
const int _ruleSegments = 48;
const double _ruleAlpha = 0.5;
const Duration _ruleDraw = Duration(milliseconds: 700);
const double _metaGap = 6;
const double _metaTracking = 0.96;
const double _saveHeight = 52;
const double _saveMinWidth = 132;
const double _saveGlyph = 16;
const double _saveGlyphGap = 9;
const double _saveTextSize = 16;
const double _saveSpinnerStroke = 2;
const EdgeInsets _savePadding = EdgeInsets.symmetric(horizontal: 28);
const BorderRadius _saveRadius = BorderRadius.all(Radius.circular(26));
const Duration _titleSaveTimeout = Duration(seconds: 20);

const BoxDecoration _sidebarGlow = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment(0, 0.2),
    radius: 1,
    colors: <Color>[Color(0x2BB8566A), Color(0x00B8566A)],
    stops: <double>[0, 0.72],
    transform: _EllipseToBox(
      focus: Alignment(0, 0.2),
      widthShare: 0.58,
      heightShare: 0.58,
    ),
  ),
);

const BoxDecoration _bottomBarGlow = BoxDecoration(
  gradient: RadialGradient(
    center: Alignment(0, 0.16),
    radius: 1,
    colors: <Color>[Color(0x2EB8566A), Color(0x00B8566A)],
    stops: <double>[0, 0.72],
    transform: _EllipseToBox(
      focus: Alignment(0, 0.16),
      widthShare: 0.85,
      heightShare: 0.48,
    ),
  ),
);

const BoxDecoration _veil = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Color(0xCC14100C),
      Color(0x0014100C),
      Color(0x0014100C),
      Color(0xE014100C),
    ],
    stops: <double>[0, 0.34, 0.58, 1],
  ),
);

class RecorderSurface extends StatelessWidget {
  const RecorderSurface({
    super.key,
    required this.onLeave,
    this.dayLine,
    this.arrangement = RecorderArrangement.voice,
    this.glow = true,
    this.holdComets = false,
    this.background,
    this.trailing,
    this.question,
    this.centre,
    this.status,
    this.actions,
    this.leaveKey = recorderLeaveKey,
    this.glassLeave = false,
    this.feedGestures,
    this.chromeOpacity = kAlwaysCompleteAnimation,
  });

  final CaptureDayLine? dayLine;
  final VoidCallback? onLeave;
  final RecorderArrangement arrangement;
  final bool glow;
  final bool holdComets;
  final Widget? background;
  final Widget? trailing;
  final Widget? question;
  final Widget? centre;
  final Widget? status;
  final Widget? actions;
  final Key leaveKey;
  final bool glassLeave;
  final Widget? feedGestures;
  final Animation<double> chromeOpacity;

  Brightness _brightness(BuildContext context) =>
      arrangement == RecorderArrangement.voice
      ? Theme.of(context).brightness
      : Brightness.dark;

  @override
  Widget build(BuildContext context) {
    final bool sidebar = stageLayoutOf(context) == ShellLayout.sidebar;
    final Brightness brightness = _brightness(context);
    final bool dark = brightness == Brightness.dark;
    final Widget stage = RecorderInkScope(
      brightness: brightness,
      child: _Stage(surface: this, sidebar: sidebar),
    );
    if (sidebar) {
      return DarkCaptionSurface(dark: dark, child: stage);
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: stage,
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.surface, required this.sidebar});

  final RecorderSurface surface;
  final bool sidebar;

  bool get _voice => surface.arrangement == RecorderArrangement.voice;

  @override
  Widget build(BuildContext context) {
    final Widget? background = surface.background;
    final Widget? feedGestures = surface.feedGestures;
    final RecorderInks inks = RecorderInks.of(context);
    return ColoredBox(
      color: inks.ground,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (background != null) ...<Widget>[
            background,
            FadeTransition(
              opacity: surface.chromeOpacity,
              child: const DecoratedBox(decoration: _veil),
            ),
          ],
          if (_voice)
            NightSky(kind: NightSkyKind.voice, holdComets: surface.holdComets)
          else if (surface.glow)
            DecoratedBox(decoration: sidebar ? _sidebarGlow : _bottomBarGlow),
          if (feedGestures != null) _quietWhenHidden(feedGestures),
          Column(
            children: <Widget>[
              _band(context, inks),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: math.max(
                      MediaQuery.paddingOf(context).bottom,
                      MediaQuery.viewInsetsOf(context).bottom,
                    ),
                  ),
                  child: _body(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _band(BuildContext context, RecorderInks inks) {
    final Widget row = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final CaptureDayLine? line = surface.dayLine;
        if (!sidebar) {
          return Row(
            children: <Widget>[
              _faded(_leave(inks)),
              Expanded(
                child: line == null
                    ? const SizedBox.shrink()
                    : Center(child: _faded(_dayLine(inks, line))),
              ),
              if (surface.trailing case final Widget trailing) trailing,
            ],
          );
        }
        return Row(
          children: <Widget>[
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _faded(_leave(inks)),
              ),
            ),
            if (line != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * _dayLineShare,
                ),
                child: _faded(_dayLine(inks, line)),
              ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: surface.trailing,
              ),
            ),
          ],
        );
      },
    );
    if (!sidebar) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          _bottomBarBandInset,
          MediaQuery.paddingOf(context).top + _bottomBarBandTop,
          _bottomBarBandInset,
          0,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _bandHeight),
          child: row,
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const WindowDragBand(
          key: recorderTopBandKey,
          height: shellTitleBarHeight,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _bandHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _sidebarBandInset),
            child: row,
          ),
        ),
      ],
    );
  }

  Widget _faded(Widget child) {
    return FadeTransition(
      opacity: surface.chromeOpacity,
      child: _quietWhenHidden(child),
    );
  }

  Widget _quietWhenHidden(Widget child) {
    final Animation<double> opacity = surface.chromeOpacity;
    return AnimatedBuilder(
      animation: opacity,
      builder: (BuildContext context, Widget? quiet) => IgnorePointer(
        ignoring: opacity.value == 0,
        child: TickerMode(enabled: opacity.value > 0, child: quiet!),
      ),
      child: child,
    );
  }

  Widget _leave(RecorderInks inks) {
    final VoidCallback? onLeave = surface.onLeave;
    final bool enabled = onLeave != null;
    if (surface.glassLeave) {
      return RecorderGlassButton(
        key: surface.leaveKey,
        label: recorderLeaveLabel,
        onPressed: onLeave,
        glyph: IconStickerGlyphIcon(
          glyph: IconStickerGlyph.close,
          color: inks.leaveGlyphBottomBar,
          size: _glassLeaveGlyph,
        ),
      );
    }
    return Pressable(
      key: surface.leaveKey,
      label: recorderLeaveLabel,
      iconOnly: true,
      onPressed: onLeave,
      surface: inks.focus,
      shape: HoverShape.circle,
      borderRadius: _leaveRadius,
      child: Opacity(
        opacity: enabled ? 1.0 : _disabledOpacity,
        child: SizedBox.square(
          dimension: _minTapTarget,
          child: Center(
            child: IconStickerGlyphIcon(
              glyph: IconStickerGlyph.close,
              color: sidebar ? inks.leaveGlyph : inks.leaveGlyphBottomBar,
              size: sidebar ? _sidebarLeaveGlyph : _bottomBarLeaveGlyph,
            ),
          ),
        ),
      ),
    );
  }

  Widget _dayLine(RecorderInks inks, CaptureDayLine line) {
    final List<Shadow>? shadows = surface.background == null
        ? null
        : const <Shadow>[
            Shadow(
              color: _titleShadow,
              offset: _titleShadowOffset,
              blurRadius: _titleShadowBlur,
            ),
          ];
    return Semantics(
      container: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(
            line.lead,
            style: TextStyle(
              fontFamily: TypographyTokens.accent,
              fontSize: sidebar ? _sidebarLeadSize : _bottomBarLeadSize,
              fontWeight: FontWeight.w600,
              color: inks.dayLead,
              shadows: shadows,
            ),
          ),
          const SizedBox(width: _dayLineGap),
          Flexible(
            child: Text(
              line.date,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TypographyTokens.sans,
                fontSize: sidebar ? _sidebarChromeSize : _bottomBarChromeSize,
                fontWeight: FontWeight.w500,
                color: inks.chrome,
                shadows: shadows,
              ),
            ),
          ),
        ],
      ),
    );
  }

  double get _questionGap {
    if (_voice) {
      return sidebar ? _voiceQuestionGapSidebar : _voiceQuestionGapBottomBar;
    }
    return sidebar ? _videoQuestionGapSidebar : _videoQuestionGapBottomBar;
  }

  Widget _body() {
    final Widget? question = surface.question;
    final Widget? centre = _voice ? _voiceGroup() : surface.centre;
    final Widget? status = _voice ? null : surface.status;
    return CustomMultiChildLayout(
      delegate: _StageBodyDelegate(
        questionGap: _questionGap,
        reserveCentre: _voice,
      ),
      children: <Widget>[
        if (centre != null) LayoutId(id: _Slot.centre, child: centre),
        if (question != null)
          LayoutId(id: _Slot.question, child: _faded(_questionFrame(question))),
        if (status != null)
          LayoutId(
            id: _Slot.status,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _videoStatusGutter,
              ),
              child: _faded(status),
            ),
          ),
        LayoutId(id: _Slot.actions, child: _faded(_actionsFrame())),
      ],
    );
  }

  Widget? _voiceGroup() {
    final Widget? centre = surface.centre;
    final Widget? status = surface.status;
    if (centre == null && status == null) {
      return null;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (centre != null)
          Flexible(
            child: FittedBox(fit: BoxFit.scaleDown, child: centre),
          ),
        if (status != null)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: sidebar
                  ? _sidebarStatusGutter
                  : _bottomBarStatusGutter,
            ),
            child: _faded(status),
          ),
      ],
    );
  }

  Widget _questionFrame(Widget question) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: sidebar ? _sidebarQuestionGutter : _bottomBarQuestionGutter,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: sidebar
              ? _sidebarQuestionMaxWidth - 2 * _sidebarQuestionGutter
              : double.infinity,
        ),
        child: question,
      ),
    );
  }

  Widget _actionsFrame() {
    final double height = _voice
        ? _voiceActionsHeight
        : (sidebar ? _videoActionsHeightSidebar : _videoActionsHeightBottomBar);
    final double foot = switch ((_voice, sidebar)) {
      (true, true) => 0,
      (true, false) => _voiceActionsFootBottomBar,
      (false, true) => _videoActionsFootSidebar,
      (false, false) => _videoActionsFootBottomBar,
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(
        sidebar ? _sidebarActionsGutter : _bottomBarActionsGutter,
        0,
        sidebar ? _sidebarActionsGutter : _bottomBarActionsGutter,
        foot,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Center(heightFactor: 1, child: surface.actions),
      ),
    );
  }
}

class RecorderFadeSwitch extends StatefulWidget {
  const RecorderFadeSwitch({super.key, this.child, this.collapsing = false});

  final Widget? child;
  final bool collapsing;

  @override
  State<RecorderFadeSwitch> createState() => _RecorderFadeSwitchState();
}

class _RecorderFadeSwitchState extends State<RecorderFadeSwitch> {
  int _generation = 0;

  static Widget _fadeSlot(Widget child, Animation<double> animation) =>
      _FadeSlot(animation: animation, child: child);

  static Widget _collapsingFadeSlot(
    Widget child,
    Animation<double> animation,
  ) => SizeTransition(
    sizeFactor: animation,
    alignment: Alignment.topCenter,
    fixedCrossAxisSizeFactor: 1,
    child: _FadeSlot(animation: animation, child: child),
  );

  static bool _holdsSameContent(Widget? before, Widget? after) {
    if (before == null || after == null) {
      return before == after;
    }
    return Widget.canUpdate(before, after);
  }

  @override
  void didUpdateWidget(RecorderFadeSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_holdsSameContent(oldWidget.child, widget.child)) {
      _generation += 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Motion.fade,
      switchInCurve: Motion.fadeCurve,
      switchOutCurve: Motion.fadeCurve,
      transitionBuilder: widget.collapsing ? _collapsingFadeSlot : _fadeSlot,
      child: KeyedSubtree(
        key: ValueKey<int>(_generation),
        child: widget.child ?? const SizedBox.shrink(),
      ),
    );
  }
}

class _FadeSlot extends StatelessWidget {
  const _FadeSlot({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: animation,
      child: AnimatedBuilder(
        animation: animation,
        builder: (BuildContext context, Widget? content) {
          final bool leaving = animation.status == AnimationStatus.reverse;
          return ExcludeFocus(
            excluding: leaving,
            child: IgnorePointer(ignoring: leaving, child: content),
          );
        },
        child: child,
      ),
    );
  }
}

mixin RecorderChromeFade<T extends StatefulWidget> on State<T>, TickerProvider {
  late final AnimationController _chrome = AnimationController(
    vsync: this,
    duration: Motion.fade,
    value: 1,
  );
  late final CurvedAnimation _chromeOpacity = CurvedAnimation(
    parent: _chrome,
    curve: Motion.fadeCurve,
  );
  late final Animation<double> _takeIndicatorOpacity = ReverseAnimation(
    _chromeOpacity,
  );
  Timer? _chromeTimer;
  bool _chromeHidden = false;
  bool _focusWithin = false;
  bool _accessibleNavigation = false;
  bool _autoHideArmed = false;

  bool get chromeControlsEnabled;

  bool get takeIsRunning;

  bool get chromeWordsHeld => false;

  Animation<double> get chromeOpacity => _chromeOpacity;

  Animation<double> get takeIndicatorOpacity => _takeIndicatorOpacity;

  bool get showsTakeIndicator => _chromeHidden || !_chrome.isCompleted;

  @override
  void initState() {
    super.initState();
    _chrome.addStatusListener(_onChromeStatus);
    SemanticsBinding.instance.addSemanticsEnabledListener(
      _onSemanticsEnabledChanged,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chrome.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Motion.fade;
    _accessibleNavigation = _readAccessibleNavigation();
    followChrome();
  }

  @override
  void dispose() {
    SemanticsBinding.instance.removeSemanticsEnabledListener(
      _onSemanticsEnabledChanged,
    );
    _chromeTimer?.cancel();
    _chromeTimer = null;
    _chrome.removeStatusListener(_onChromeStatus);
    _chromeOpacity.dispose();
    _chrome.dispose();
    super.dispose();
  }

  bool _readAccessibleNavigation() {
    final bool navigation = MediaQuery.accessibleNavigationOf(context);
    if (isDesktopPlatform(Theme.of(context).platform)) {
      return navigation || SemanticsBinding.instance.semanticsEnabled;
    }
    return navigation;
  }

  void _onSemanticsEnabledChanged() {
    if (!mounted) {
      return;
    }
    setState(() => _accessibleNavigation = _readAccessibleNavigation());
    followChrome();
  }

  void _onChromeStatus(AnimationStatus status) {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _canAutoHideChrome =>
      !chromeWordsHeld &&
      canAutoHideVideoControls(
        controlsEnabled: chromeControlsEnabled,
        isPlaying: takeIsRunning,
        focusWithin: _focusWithin,
        accessibleNavigation: _accessibleNavigation,
      );

  bool get _chromeVisible => videoControlsVisible(
    canAutoHide: _canAutoHideChrome,
    hidden: _chromeHidden,
  );

  void followChrome() {
    final bool canAutoHide = _canAutoHideChrome;
    if (canAutoHide && !_autoHideArmed) {
      _restartChromeTimer();
    }
    if (!canAutoHide) {
      _chromeTimer?.cancel();
      _chromeTimer = null;
      _chromeHidden = false;
    }
    _autoHideArmed = canAutoHide;
    _driveChrome();
  }

  void _driveChrome() {
    if (_chromeVisible) {
      _chrome.forward();
    } else {
      _chrome.reverse();
    }
  }

  void _restartChromeTimer() {
    _chromeTimer?.cancel();
    _chromeTimer = _canAutoHideChrome
        ? Timer(recorderChromeHold, _hideChrome)
        : null;
  }

  void _hideChrome() {
    _chromeTimer = null;
    if (!mounted || !_canAutoHideChrome) {
      return;
    }
    setState(() => _chromeHidden = true);
    _driveChrome();
  }

  void revealChrome() {
    if (_chromeHidden) {
      setState(() => _chromeHidden = false);
    }
    _restartChromeTimer();
    _driveChrome();
  }

  void _onFocusWithin(bool hasFocus) {
    if (!mounted || hasFocus == _focusWithin) {
      return;
    }
    setState(() => _focusWithin = hasFocus);
    followChrome();
  }

  KeyEventResult _onAnyKey(FocusNode node, KeyEvent event) {
    revealChrome();
    return KeyEventResult.ignored;
  }

  Widget revealsChromeOnActivity({required Widget child}) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (PointerDownEvent _) => revealChrome(),
      onPointerMove: (PointerMoveEvent _) => revealChrome(),
      child: MouseRegion(
        opaque: false,
        onHover: (PointerHoverEvent _) => revealChrome(),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onKeyEvent: _onAnyKey,
          child: child,
        ),
      ),
    );
  }

  Widget holdsChromeWhileFocused({required Widget child}) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: _onFocusWithin,
      child: child,
    );
  }
}

class RecorderKeptName {
  const RecorderKeptName({
    required this.controller,
    required this.suggestedName,
    required this.day,
    required this.onSave,
    this.saving = false,
    this.silent = false,
    this.onLetGo,
  });

  final TextEditingController controller;
  final String suggestedName;
  final DateTime day;
  final VoidCallback onSave;
  final bool saving;
  final bool silent;
  final VoidCallback? onLetGo;

  VoidCallback? get save => saving ? null : onSave;

  VoidCallback? get letGo => saving ? null : onLetGo;
}

String recorderKeptMeta({
  required Duration elapsed,
  required RecorderArrangement arrangement,
  required DateTime day,
  required bool sidebar,
}) {
  final String duration = formatMediaDuration(elapsed.inMilliseconds);
  if (sidebar) {
    return duration;
  }
  final String kind = switch (arrangement) {
    RecorderArrangement.voice => 'VOICE',
    RecorderArrangement.video => 'VIDEO',
  };
  final String weekday = weekdayNames(firstWeekday: day.weekday).first;
  final String date = '$weekday ${day.day} ${monthName(day.month)}';
  return '$duration · $kind · ${date.toUpperCase()}';
}

class RecorderNameStep extends StatelessWidget {
  const RecorderNameStep({
    super.key,
    required this.kept,
    required this.arrangement,
    required this.elapsed,
    required this.onDismiss,
    this.errorMessage,
  });

  final RecorderKeptName kept;
  final RecorderArrangement arrangement;
  final Duration elapsed;
  final VoidCallback onDismiss;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final bool sidebar = stageLayoutOf(context) == ShellLayout.sidebar;
    final RecorderInks inks = RecorderInks.of(context);
    final String? errorMessage = this.errorMessage;
    final Alignment lead = sidebar ? Alignment.center : Alignment.centerLeft;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _nameMaxWidth),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: sidebar
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: lead,
            child: RecorderStatusLine(
              phase: StagePhase.kept,
              elapsed: elapsed,
              inline: true,
            ),
          ),
          SizedBox(height: sidebar ? _sidebarKeptGap : _bottomBarKeptGap),
          RecorderNameField(kept: kept, sidebar: sidebar, onDismiss: onDismiss),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) =>
                Align(
                  alignment: lead,
                  child: RecorderInkRule(
                    key: recorderNameRuleKey,
                    width: sidebar
                        ? math.min(_sidebarRuleWidth, constraints.maxWidth)
                        : constraints.maxWidth,
                    color: inks.status.withValues(alpha: _ruleAlpha),
                  ),
                ),
          ),
          const SizedBox(height: _metaGap),
          Text(
            recorderKeptMeta(
              elapsed: elapsed,
              arrangement: arrangement,
              day: kept.day,
              sidebar: sidebar,
            ),
            key: recorderNameMetaKey,
            textAlign: sidebar ? TextAlign.center : TextAlign.start,
            style: context.textStyles.captionSans.copyWith(
              fontWeight: FontWeight.w500,
              letterSpacing: _metaTracking,
              color: inks.chrome,
            ),
          ),
          if (kept.silent)
            Padding(
              padding: const EdgeInsets.only(top: _silentNoteGap),
              child: Align(
                alignment: lead,
                child: HearingStatusLine(
                  line: HearingLine.noSound,
                  textAlign: sidebar ? TextAlign.center : TextAlign.start,
                ),
              ),
            ),
          if (errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: _metaGap),
              child: Semantics(
                container: true,
                liveRegion: true,
                child: Text(
                  errorMessage,
                  key: recorderNameErrorKey,
                  textAlign: sidebar ? TextAlign.center : TextAlign.start,
                  style: context.textStyles.captionSans.copyWith(
                    fontWeight: FontWeight.w500,
                    color: inks.error,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class RecorderNameField extends StatefulWidget {
  const RecorderNameField({
    super.key,
    required this.kept,
    required this.sidebar,
    required this.onDismiss,
  });

  final RecorderKeptName kept;
  final bool sidebar;
  final VoidCallback onDismiss;

  @override
  State<RecorderNameField> createState() => _RecorderNameFieldState();
}

class _RecorderNameFieldState extends State<RecorderNameField> {
  final FocusNode _focus = FocusNode(debugLabel: 'recorder-name');

  @override
  void initState() {
    super.initState();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  bool get _composing {
    final TextRange composing = widget.kept.controller.value.composing;
    return composing.isValid && !composing.isCollapsed;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final LogicalKeyboardKey key = event.logicalKey;
    final bool enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (!enter && key != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (_composing) {
      return KeyEventResult.skipRemainingHandlers;
    }
    if (event is KeyDownEvent) {
      if (enter) {
        widget.kept.save?.call();
      } else {
        widget.onDismiss();
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final bool sidebar = widget.sidebar;
    final RecorderInks inks = RecorderInks.of(context);
    final TextStyle style = context.textStyles.titleSerif.copyWith(
      fontSize: sidebar ? _sidebarNameSize : _bottomBarNameSize,
      fontWeight: FontWeight.w400,
      height: _nameLeading,
      color: inks.title,
    );
    return Material(
      type: MaterialType.transparency,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: Padding(
          padding: const EdgeInsets.only(bottom: _nameUnderRule),
          child: KeyboardFocusBuilder(
            focusNode: _focus,
            builder: (BuildContext context, bool shown) => Stack(
              fit: StackFit.passthrough,
              clipBehavior: Clip.none,
              children: <Widget>[
                _field(sidebar, style, inks),
                if (shown) _keyboardRing(context, inks.focus),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _keyboardRing(BuildContext context, FocusRingSurface surface) {
    return Positioned.fill(
      left: -_nameRingOutset,
      top: -_nameRingOutset,
      right: -_nameRingOutset,
      bottom: -_nameRingOutset,
      child: IgnorePointer(
        child: CustomPaint(
          key: focusRingKey,
          painter: _NameRingPainter(
            color: surface.colorIn(context.colors),
            width: surface.width,
          ),
        ),
      ),
    );
  }

  Widget _field(bool sidebar, TextStyle style, RecorderInks inks) {
    return Semantics(
      label: recorderNameLabel,
      child: TextField(
        key: recorderNameFieldKey,
        controller: widget.kept.controller,
        focusNode: _focus,
        readOnly: widget.kept.saving,
        minLines: 1,
        maxLines: _nameMaxLines,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.done,
        textCapitalization: TextCapitalization.sentences,
        textAlign: sidebar ? TextAlign.center : TextAlign.start,
        cursorColor: inks.caret,
        style: style,
        decoration: InputDecoration.collapsed(
          hintText: widget.kept.suggestedName,
          hintStyle: style.copyWith(color: inks.chrome),
        ),
        onSubmitted: (String _) => widget.kept.save?.call(),
      ),
    );
  }
}

class _NameRingPainter extends CustomPainter {
  const _NameRingPainter({required this.color, required this.width});

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    Border.all(
      color: color,
      width: width,
    ).paint(canvas, Offset.zero & size, borderRadius: _nameRingRadius);
  }

  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_NameRingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.width != width;
}

class RecorderInkRule extends StatefulWidget {
  const RecorderInkRule({super.key, required this.width, required this.color});

  final double width;
  final Color color;

  @override
  State<RecorderInkRule> createState() => _RecorderInkRuleState();
}

class _RecorderInkRuleState extends State<RecorderInkRule>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: _ruleDraw,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _draw.value = 1;
    } else if (_draw.isDismissed) {
      _draw.forward();
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.width,
        height: _ruleHeight,
        child: CustomPaint(
          painter: _InkRulePainter(
            progress: CurvedAnimation(parent: _draw, curve: Curves.easeOut),
            color: widget.color,
          ),
        ),
      ),
    );
  }
}

class _InkRulePainter extends CustomPainter {
  _InkRulePainter({required this.progress, required this.color})
    : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  static double _spine(double t) =>
      _ruleBaseline +
      math.sin(t * 7.3 + 0.4) * 0.55 +
      math.sin(t * 2.2 + 1) * 0.45 -
      t * 0.6;

  static double _thickness(double t) =>
      (0.25 + 1.55 * math.pow(math.sin(math.pi * t), 0.45)) * (1.12 - 0.32 * t);

  @override
  void paint(Canvas canvas, Size size) {
    final double drawn = progress.value.clamp(0.0, 1.0) * size.width;
    if (drawn <= 0 || size.isEmpty) {
      return;
    }
    final List<Offset> top = <Offset>[];
    final List<Offset> bottom = <Offset>[];
    for (int i = 0; i <= _ruleSegments; i++) {
      final double t = i / _ruleSegments;
      final double y = _spine(t);
      final double half = _thickness(t) / 2;
      top.add(Offset(t * size.width, y - half));
      bottom.add(Offset(t * size.width, y + half));
    }
    final Path stroke = Path()..moveTo(top.first.dx, top.first.dy);
    for (final Offset point in top.skip(1)) {
      stroke.lineTo(point.dx, point.dy);
    }
    for (final Offset point in bottom.reversed) {
      stroke.lineTo(point.dx, point.dy);
    }
    stroke.close();
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, drawn, size.height))
      ..drawPath(stroke, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_InkRulePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class RecorderNameSave extends StatelessWidget {
  const RecorderNameSave({super.key, required this.kept});

  final RecorderKeptName kept;

  @override
  Widget build(BuildContext context) {
    final Color fill = context.colors.accentDeep;
    final Color ink = Theme.of(context).colorScheme.onPrimary;
    final RecorderInks inks = RecorderInks.of(context);
    final VoidCallback? onSave = kept.save;
    final String label = kept.silent
        ? recorderNameSaveAnywayLabel
        : recorderNameSaveLabel;
    return Pressable(
      key: recorderNameSaveKey,
      label: label,
      onPressed: onSave,
      surface: inks.focus,
      shape: HoverShape.pill,
      borderRadius: _saveRadius,
      paintsHover: false,
      ringsFace: true,
      builder: (BuildContext context, bool hovered) => FocusRingFace(
        borderRadius: _saveRadius,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: HoverStyle.decoration(
            color: hovered
                ? HoverStyle.of(context, inks.focus, HoverShape.pill)
                : null,
            shape: HoverShape.pill,
            borderRadius: _saveRadius,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(color: fill, borderRadius: _saveRadius),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: _saveHeight,
                minWidth: _saveMinWidth,
              ),
              child: Padding(
                padding: _savePadding,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (kept.saving) ...<Widget>[
                      SizedBox.square(
                        dimension: _saveGlyph,
                        child: CircularProgressIndicator(
                          color: ink,
                          strokeWidth: _saveSpinnerStroke,
                        ),
                      ),
                      const SizedBox(width: _saveGlyphGap),
                    ] else if (!kept.silent) ...<Widget>[
                      IconStickerGlyphIcon(
                        glyph: IconStickerGlyph.check,
                        color: ink,
                        size: _saveGlyph,
                      ),
                      const SizedBox(width: _saveGlyphGap),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: context.textStyles.buttonSans.copyWith(
                          fontSize: _saveTextSize,
                          color: ink,
                        ),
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

class RecorderNameLetGo extends StatelessWidget {
  const RecorderNameLetGo({super.key, required this.kept});

  final RecorderKeptName kept;

  @override
  Widget build(BuildContext context) {
    final RecorderInks inks = RecorderInks.of(context);
    return Pressable(
      key: recorderNameLetGoKey,
      label: letGoConfirmLabel,
      onPressed: kept.letGo,
      surface: inks.focus,
      shape: HoverShape.pill,
      borderRadius: _letGoRadius,
      builder: (BuildContext context, bool hovered) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _letGoMinHeight),
        child: Padding(
          padding: _letGoPadding,
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              letGoConfirmLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TypographyTokens.sans,
                fontSize: _letGoTextSize,
                fontWeight: FontWeight.w500,
                color: inks.letGo,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class RecorderNameFoot extends StatelessWidget {
  const RecorderNameFoot({super.key, required this.kept, this.gap = 24});

  final RecorderKeptName kept;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (!kept.silent || kept.onLetGo == null) {
      return RecorderNameSave(kept: kept);
    }
    return OverflowBar(
      spacing: gap,
      overflowSpacing: _footStackGap,
      overflowAlignment: OverflowBarAlignment.end,
      children: <Widget>[
        RecorderNameLetGo(kept: kept),
        RecorderNameSave(kept: kept),
      ],
    );
  }
}

Future<bool> letGoKeptLog(
  ProviderContainer scope, {
  required String entryId,
  Duration timeout = _titleSaveTimeout,
}) async {
  try {
    await scope
        .read(journalRepositoryProvider)
        .softDeleteEntry(entryId)
        .timeout(timeout);
    return true;
  } on Exception catch (error) {
    debugPrint('Recorded log let-go failed: $error');
    return false;
  }
}

Future<bool> nameRecordedLog(
  ProviderContainer scope, {
  required String entryId,
  required String title,
  Duration timeout = _titleSaveTimeout,
}) async {
  final String trimmed = title.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  try {
    await scope
        .read(journalRepositoryProvider)
        .setEntryTitle(entryId, trimmed)
        .timeout(timeout);
    return true;
  } catch (error, stackTrace) {
    debugPrint('Recorded log title failed: $error\n$stackTrace');
    return false;
  }
}

void showRecorderKeptToast(BuildContext context, {required String message}) {
  showTransientToast(
    context,
    message,
    after: ModalRoute.of(context)?.completed,
  );
}

enum _Slot { centre, question, status, actions }

class _StageBodyDelegate extends MultiChildLayoutDelegate {
  _StageBodyDelegate({required this.questionGap, required this.reserveCentre});

  final double questionGap;
  final bool reserveCentre;

  @override
  void performLayout(Size size) {
    final double width = size.width;
    final Size actions = layoutChild(
      _Slot.actions,
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: size.height),
    );
    final double actionsTop = size.height - actions.height;
    positionChild(_Slot.actions, Offset(0, actionsTop));

    double floor = actionsTop;
    if (hasChild(_Slot.status)) {
      final Size status = layoutChild(
        _Slot.status,
        BoxConstraints(maxWidth: width, maxHeight: math.max(0, floor)),
      );
      floor -= status.height;
      positionChild(_Slot.status, Offset((width - status.width) / 2, floor));
    }

    Size centre = Size.zero;
    if (hasChild(_Slot.centre)) {
      centre = layoutChild(
        _Slot.centre,
        BoxConstraints(
          maxWidth: width,
          maxHeight: reserveCentre ? math.max(0, floor) : size.height,
        ),
      );
    }

    double ceiling = 0;
    if (hasChild(_Slot.question)) {
      final double reserved = reserveCentre ? centre.height : 0;
      final Size question = layoutChild(
        _Slot.question,
        BoxConstraints(
          maxWidth: width,
          maxHeight: math.max(0, floor - questionGap - reserved),
        ),
      );
      positionChild(
        _Slot.question,
        Offset((width - question.width) / 2, questionGap),
      );
      ceiling = questionGap + question.height;
    }

    if (hasChild(_Slot.centre)) {
      final double centred = ceiling + (floor - ceiling - centre.height) / 2;
      final double top = reserveCentre
          ? math.min(math.max(centred, ceiling), floor - centre.height)
          : centred;
      positionChild(_Slot.centre, Offset((width - centre.width) / 2, top));
    }
  }

  @override
  bool shouldRelayout(_StageBodyDelegate oldDelegate) =>
      oldDelegate.questionGap != questionGap ||
      oldDelegate.reserveCentre != reserveCentre;
}

class _EllipseToBox extends GradientTransform {
  const _EllipseToBox({
    required this.focus,
    required this.widthShare,
    required this.heightShare,
  });

  final Alignment focus;
  final double widthShare;
  final double heightShare;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final double side = bounds.shortestSide;
    if (side <= 0) {
      return Matrix4.identity();
    }
    final Offset origin = focus.withinRect(bounds);
    return Matrix4.translationValues(origin.dx, origin.dy, 0)
        .multiplied(
          Matrix4.diagonal3Values(
            widthShare * bounds.width / side,
            heightShare * bounds.height / side,
            1,
          ),
        )
        .multiplied(Matrix4.translationValues(-origin.dx, -origin.dy, 0));
  }
}
