import 'dart:math' as math;

import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:material_ui/material_ui.dart';

const String onboardingContinueLabel = 'Continue';

const Key onboardingPrimaryKey = ValueKey<String>('onboarding-primary');
const Key onboardingForwardArrowKey = ValueKey<String>(
  'onboarding-forward-arrow',
);

const double onboardingCircle = 48;

const Duration _nudgeCycle = Duration(seconds: 6);
const double _nudgeCycleSeconds = 6;
const double _nudgeWindow = 1.2;
const double _nudgeBeat = 0.6;
const double _nudgeReach = 4;
const double _nudgeEcho = 0.6;
const double _arrowSize = 20;
const double _arrowStroke = 2.3;
const double _labelGap = 8;
const EdgeInsets _pillPadding = EdgeInsets.only(left: 20, right: 14);

const Color _cream = Palette.creamOnSoil;
const Color _sceneTint = Color.fromRGBO(28, 22, 16, 0.38);
const BorderRadius _round = BorderRadius.all(
  Radius.circular(onboardingCircle / 2),
);
const List<Shadow> _creamShadow = <Shadow>[
  Shadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 1)),
];

enum OnboardingBackdrop {
  paper,
  dark,
  meadow;

  bool get cream => this != OnboardingBackdrop.paper;
}

double onboardingNudgeAt(double seconds) {
  final double t = seconds % _nudgeCycleSeconds;
  if (t >= _nudgeWindow) {
    return 0;
  }
  final double beat = (t % _nudgeBeat) / _nudgeBeat;
  return _nudgeReach *
      math.sin(math.pi * beat) *
      (t < _nudgeBeat ? 1 : _nudgeEcho);
}

String onboardingSentenceCase(String text) {
  final String trimmed = text.replaceAll('…', '').trim();
  if (trimmed.isEmpty) {
    return '';
  }
  return trimmed[0].toUpperCase() + trimmed.substring(1);
}

class OnboardingForwardButton extends StatefulWidget {
  const OnboardingForwardButton({
    super.key,
    required this.backdrop,
    required this.ready,
    required this.onPressed,
    this.label,
  });

  final OnboardingBackdrop backdrop;
  final bool ready;
  final VoidCallback? onPressed;
  final String? label;

  @override
  State<OnboardingForwardButton> createState() =>
      _OnboardingForwardButtonState();
}

class _OnboardingForwardButtonState extends State<OnboardingForwardButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _nudgeCycle,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(OnboardingForwardButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow();
  }

  void _follow() {
    if (!widget.ready || MediaQuery.disableAnimationsOf(context)) {
      _clock
        ..stop()
        ..value = 0;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Color _restEdge(FieldNotesColors colors) => switch (widget.backdrop) {
    OnboardingBackdrop.meadow => _cream.withValues(alpha: 0.28),
    OnboardingBackdrop.dark => _cream.withValues(alpha: 0.3),
    OnboardingBackdrop.paper => colors.ink.withValues(alpha: 0.2),
  };

  Color? get _restFill => switch (widget.backdrop) {
    OnboardingBackdrop.meadow => _cream.withValues(alpha: 0.08),
    OnboardingBackdrop.dark || OnboardingBackdrop.paper => null,
  };

  Widget _arrow(Color ink) => AnimatedBuilder(
    animation: _clock,
    builder: (BuildContext context, Widget? painted) => Transform.translate(
      key: onboardingForwardArrowKey,
      offset: Offset(
        widget.ready ? onboardingNudgeAt(_clock.value * _nudgeCycleSeconds) : 0,
        0,
      ),
      child: painted,
    ),
    child: CustomPaint(
      size: const Size.square(_arrowSize),
      painter: _ArrowPainter(ink),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final bool ready = widget.ready;
    final String? label = widget.label;
    final Color restInk = widget.backdrop.cream ? _cream : colors.ink;
    final Color arrowInk = ready
        ? Palette.onAccent
        : restInk.withValues(alpha: 0.38);
    final BoxBorder edge = ready
        ? Border.all(color: colors.line, width: Shapes.outlineWidth)
        : Border.all(color: _restEdge(colors), width: 1.5);
    final Widget face = label == null
        ? SizedBox.square(
            dimension: onboardingCircle,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(shape: BoxShape.circle, border: edge),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ready ? Palette.coral : _restFill,
                  boxShadow: ready ? context.shadows.emphasis : null,
                ),
                child: Center(child: _arrow(arrowInk)),
              ),
            ),
          )
        : SizedBox(
            height: onboardingCircle,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(borderRadius: _round, border: edge),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: _round,
                  color: Palette.coral,
                  boxShadow: context.shadows.emphasis,
                ),
                child: Padding(
                  padding: _pillPadding,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: TypographyTokens.sans,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Palette.onAccent,
                        ),
                      ),
                      const SizedBox(width: _labelGap),
                      _arrow(Palette.onAccent),
                    ],
                  ),
                ),
              ),
            ),
          );
    final String name = label ?? onboardingContinueLabel;
    return Pressable(
      key: onboardingPrimaryKey,
      label: name,
      tooltip: name,
      onPressed: widget.onPressed,
      surface: ready || widget.backdrop.cream
          ? FocusRingSurface.dark
          : FocusRingSurface.light,
      shape: label == null ? HoverShape.circle : HoverShape.pill,
      borderRadius: _round,
      child: face,
    );
  }
}

class OnboardingWaitingLine extends StatelessWidget {
  const OnboardingWaitingLine({
    super.key,
    required this.text,
    required this.cream,
  });

  final String text;
  final bool cream;

  @override
  Widget build(BuildContext context) {
    final String shown = onboardingSentenceCase(text);
    if (shown.isEmpty) {
      return const SizedBox.shrink();
    }
    return Semantics(
      liveRegion: true,
      child: Text(
        shown,
        textAlign: TextAlign.center,
        maxLines: 2,
        style: TextStyle(
          fontFamily: TypographyTokens.serif,
          fontStyle: FontStyle.italic,
          fontSize: 15.5,
          fontWeight: FontWeight.w500,
          height: 1.2,
          color: cream ? _cream : FieldNotesColors.light.mutedDeep,
          shadows: cream ? _creamShadow : null,
        ),
      ),
    );
  }
}

class OnboardingGlassCircle extends StatelessWidget {
  const OnboardingGlassCircle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      tone: GlassTone.scene,
      tint: _sceneTint,
      borderRadius: _round,
      clipsChild: false,
      child: child,
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    canvas.drawPath(
      Path()
        ..moveTo(5, 12)
        ..lineTo(19, 12)
        ..moveTo(13.2, 6.2)
        ..lineTo(19, 12)
        ..lineTo(13.2, 17.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _arrowStroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => oldDelegate.color != color;
}
