import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import 'package:field_notes/design/focus/keyboard_focus_builder.dart';
import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/settings/season_pick.dart';

const Color meadowCream = Color.fromRGBO(251, 243, 228, 1);
const Color meadowKickerInk = Color.fromRGBO(246, 201, 184, 1);
const Color meadowGold = Color.fromRGBO(242, 193, 78, 1);
const Color meadowGlassFill = Color.fromRGBO(28, 22, 16, 0.5);
const Color meadowGlassEdge = Color.fromRGBO(255, 250, 240, 0.24);
const Color meadowGlassHighlight = Color.fromRGBO(255, 255, 255, 0.14);
const Color meadowPopoverScrim = Color.fromRGBO(20, 14, 8, 0.2);
const Color meadowRowSelected = Color.fromRGBO(255, 250, 240, 0.18);
const Color meadowRowChosen = Color.fromRGBO(20, 14, 8, 0.32);
const Color meadowTextShadow = Color.fromRGBO(0, 0, 0, 0.4);
const Cubic meadowEase = Cubic(0.2, 0.8, 0.2, 1);
const Duration meadowPopoverRise = Duration(milliseconds: 200);
const double meadowPopoverBlur = 20;
const double meadowTipBlur = 16;
const double meadowPopoverInset = 12;
const double meadowPopoverLift = 56;
const double meadowPopoverMaxShare = 0.62;
const double meadowPhoneControlHeight = 48;
const double meadowPhoneDockRadius = 14;
const Color meadowFocusHalo = Palette.mediaBlack;
const double meadowFocusHaloWidth = 2;
const ValueKey<String> meadowFocusHaloKey = ValueKey<String>(
  'meadow-focus-halo',
);
const String meadowPopoverDismissLabel = 'Close';
const ValueKey<String> meadowPopoverScrimKey = ValueKey<String>(
  'meadow-popover-scrim',
);
const ValueKey<String> meadowPopoverKey = ValueKey<String>('meadow-popover');
const ValueKey<String> meadowSeasonButtonKey = ValueKey<String>(
  'meadow-season-button',
);
const String meadowSeasonTooltip = 'Season';
const String meadowSeasonHeading = 'season';
const double meadowSeasonTarget = 44;

String meadowSeasonChoiceLabel(SeasonPick pick) => switch (pick) {
  SeasonPick.followsYear => 'Follows the year',
  SeasonPick.spring => 'Spring',
  SeasonPick.summer => 'Summer',
  SeasonPick.autumn => 'Autumn',
  SeasonPick.winter => 'Winter',
};

String meadowSeasonControlLabel(SeasonPick pick) =>
    '$meadowSeasonTooltip, ${meadowSeasonChoiceLabel(pick)}';

final Path meadowSeasonLeaf = Path()
  ..moveTo(5, 19)
  ..cubicTo(5, 10, 10, 5, 19, 5)
  ..cubicTo(19, 14, 14, 19, 5, 19)
  ..close()
  ..moveTo(5, 19)
  ..lineTo(13, 11);

final Path _choiceCheck = Path()
  ..moveTo(5, 12.5)
  ..lineTo(10, 17)
  ..lineTo(19, 7);

const List<BoxShadow> _popoverShadows = <BoxShadow>[
  BoxShadow(
    color: Color.fromRGBO(0, 0, 0, 0.65),
    offset: Offset(0, 18),
    blurRadius: 40,
    spreadRadius: -16,
  ),
];
const double _riseDistance = 10;
const double _saturation = 1.5;

Color meadowCreamAt(double opacity) => meadowCream.withValues(alpha: opacity);

Color meadowGlassWhite(double opacity) =>
    Color.fromRGBO(255, 250, 240, opacity);

const List<double> _saturationMatrix = <double>[
  0.213 + 0.787 * _saturation,
  0.715 - 0.715 * _saturation,
  0.072 - 0.072 * _saturation,
  0,
  0,
  0.213 - 0.213 * _saturation,
  0.715 + 0.285 * _saturation,
  0.072 - 0.072 * _saturation,
  0,
  0,
  0.213 - 0.213 * _saturation,
  0.715 - 0.715 * _saturation,
  0.072 + 0.928 * _saturation,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

ui.ImageFilter meadowGlassFilter(double sigma) => ui.ImageFilter.compose(
  outer: const ColorFilter.matrix(_saturationMatrix),
  inner: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
);

TextStyle meadowSans(double size, {double opacity = 1, FontWeight? weight}) =>
    TextStyle(
      fontFamily: TypographyTokens.sans,
      fontSize: size,
      fontWeight: weight ?? FontWeight.w600,
      color: meadowCreamAt(opacity),
    );

class MeadowGlass extends StatelessWidget {
  const MeadowGlass({
    super.key,
    required this.borderRadius,
    required this.child,
    this.blur = meadowPopoverBlur,
    this.fill = meadowGlassFill,
    this.edge = meadowGlassEdge,
    this.padding = EdgeInsets.zero,
    this.shadows = _popoverShadows,
  });

  final BorderRadius borderRadius;
  final Widget child;
  final double blur;
  final Color fill;
  final Color edge;
  final EdgeInsetsGeometry padding;
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    final Border border = Border.all(color: edge, width: glassBorderWidth);
    return CustomPaint(
      foregroundPainter: GlassShadowPainter(
        shadows: shadows,
        borderRadius: borderRadius,
      ),
      child: SharedBackdropPane(
        borderRadius: borderRadius,
        fallback: meadowGlassFilter(blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            border: border,
            borderRadius: borderRadius,
          ),
          child: CustomPaint(
            painter: GlassHighlightPainter(
              color: meadowGlassHighlight,
              borderRadius: borderRadius,
              insets: border.dimensions as EdgeInsets,
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class MeadowChromeBlock extends StatelessWidget {
  const MeadowChromeBlock({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Listener(behavior: HitTestBehavior.opaque, child: child);
  }
}

class MeadowGlassButton extends StatefulWidget {
  const MeadowGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
    this.tooltip,
    this.width,
    this.padding = EdgeInsets.zero,
    this.selected,
    this.value,
    this.grouped = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget child;
  final String? tooltip;
  final double? width;
  final EdgeInsetsGeometry padding;
  final bool? selected;
  final String? value;
  final bool grouped;

  @override
  State<MeadowGlassButton> createState() => _MeadowGlassButtonState();
}

class _MeadowGlassButtonState extends State<MeadowGlassButton> {
  final FocusNode _focus = FocusNode(debugLabel: 'meadow glass button');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double? width = widget.width;
    final bool round = width == meadowPhoneControlHeight;
    final BorderRadius radius = BorderRadius.all(
      Radius.circular(
        round ? meadowPhoneControlHeight / 2 : meadowPhoneDockRadius,
      ),
    );
    final Widget glass = GlassSurface(
      tone: GlassTone.scene,
      borderRadius: radius,
      padding: widget.padding,
      grouped: widget.grouped,
      castsShadow: !widget.grouped,
      child: Center(widthFactor: width == null ? 1 : null, child: widget.child),
    );
    return Pressable(
      label: widget.label,
      onPressed: widget.onPressed,
      tooltip: widget.tooltip,
      selected: widget.selected,
      value: widget.value,
      focusNode: _focus,
      surface: FocusRingSurface.dark,
      shape: round ? HoverShape.circle : HoverShape.rounded,
      borderRadius: radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          SizedBox(
            width: width,
            height: meadowPhoneControlHeight,
            child: HoverFill(
              surface: FocusRingSurface.dark,
              hovered: hovered,
              borderRadius: radius,
              child: widget.grouped
                  ? _MeadowDockGlass(
                      shadow: GlassShadowPainter(
                        shadows: GlassTone.scene
                            .colorsFor(Theme.of(context).brightness)
                            .shadows,
                        borderRadius: radius,
                      ),
                      child: glass,
                    )
                  : glass,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: KeyboardFocusBuilder(
                focusNode: _focus,
                builder: (BuildContext context, bool shown) => shown
                    ? CustomPaint(
                        key: meadowFocusHaloKey,
                        painter: _MeadowFocusHaloPainter(borderRadius: radius),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MeadowFocusHaloPainter extends CustomPainter {
  const _MeadowFocusHaloPainter({required this.borderRadius});

  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    Border.all(color: meadowFocusHalo, width: meadowFocusHaloWidth).paint(
      canvas,
      (Offset.zero & size).inflate(meadowFocusHaloWidth),
      borderRadius:
          borderRadius +
          const BorderRadius.all(Radius.circular(meadowFocusHaloWidth)),
    );
  }

  @override
  bool shouldRepaint(_MeadowFocusHaloPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius;
}

class MeadowDockShadows extends SingleChildRenderObjectWidget {
  const MeadowDockShadows({super.key, required Widget super.child});

  @override
  RenderMeadowDockShadows createRenderObject(BuildContext context) =>
      RenderMeadowDockShadows();
}

class RenderMeadowDockShadows extends RenderProxyBox {
  RenderMeadowDockShadows({RenderBox? child}) : super(child);

  List<GlassShadowPainter> get shadows => <GlassShadowPainter>[
    for (final _RenderMeadowDockGlass glass in _glass()) glass.shadow,
  ];

  List<_RenderMeadowDockGlass> _glass() {
    final List<_RenderMeadowDockGlass> found = <_RenderMeadowDockGlass>[];
    void visit(RenderObject node) {
      if (node is _RenderMeadowDockGlass) {
        found.add(node);
        return;
      }
      node.visitChildren(visit);
    }

    visitChildren(visit);
    return found;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final Canvas canvas = context.canvas;
    for (final _RenderMeadowDockGlass glass in _glass()) {
      final Rect box = MatrixUtils.transformRect(
        glass.getTransformTo(this),
        Offset.zero & glass.size,
      );
      canvas
        ..save()
        ..translate(offset.dx + box.left, offset.dy + box.top);
      glass.shadow.paint(canvas, box.size);
      canvas.restore();
    }
    super.paint(context, offset);
  }
}

class _MeadowDockGlass extends SingleChildRenderObjectWidget {
  const _MeadowDockGlass({required this.shadow, required Widget super.child});

  final GlassShadowPainter shadow;

  @override
  _RenderMeadowDockGlass createRenderObject(BuildContext context) =>
      _RenderMeadowDockGlass(shadow);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeadowDockGlass renderObject,
  ) {
    renderObject.shadow = shadow;
  }
}

class _RenderMeadowDockGlass extends RenderProxyBox {
  _RenderMeadowDockGlass(this._shadow);

  GlassShadowPainter get shadow => _shadow;
  GlassShadowPainter _shadow;
  set shadow(GlassShadowPainter value) {
    if (!value.shouldRepaint(_shadow)) {
      return;
    }
    _shadow = value;
    markNeedsPaint();
  }
}

class MeadowGlassPopover extends StatelessWidget {
  const MeadowGlassPopover({
    super.key,
    required this.bottom,
    required this.onDismiss,
    required this.heading,
    required this.children,
    this.maxHeight,
    this.gap = 0,
  });

  final double bottom;
  final VoidCallback onDismiss;
  final String heading;
  final List<Widget> children;
  final double? maxHeight;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final Widget list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 2, 10, 4),
          child: Semantics(
            header: true,
            child: Text(heading, style: meadowHandStyle(15)),
          ),
        ),
        for (int index = 0; index < children.length; index++) ...<Widget>[
          if (index > 0 && gap > 0) SizedBox(height: gap),
          children[index],
        ],
      ],
    );
    final double? limit = maxHeight;
    final Widget panel = MeadowChromeBlock(
      child: MeadowGlass(
        key: meadowPopoverKey,
        borderRadius: const BorderRadius.all(Radius.circular(22)),
        padding: const EdgeInsets.all(8),
        child: limit == null
            ? list
            : ConstrainedBox(
                constraints: BoxConstraints(maxHeight: limit - 16),
                child: SingleChildScrollView(child: list),
              ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned.fill(
          child: Semantics(
            button: true,
            label: meadowPopoverDismissLabel,
            onTap: onDismiss,
            excludeSemantics: true,
            child: GestureDetector(
              key: meadowPopoverScrimKey,
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: onDismiss,
              child: const ColoredBox(color: meadowPopoverScrim),
            ),
          ),
        ),
        Positioned(
          left: meadowPopoverInset,
          right: meadowPopoverInset,
          bottom: bottom,
          child: MeadowRise(child: panel),
        ),
      ],
    );
  }
}

class MeadowRise extends StatelessWidget {
  const MeadowRise({
    super.key,
    required this.child,
    this.duration = meadowPopoverRise,
    this.distance = _riseDistance,
  });

  final Widget child;
  final Duration duration;
  final double distance;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: meadowEase,
      builder: (BuildContext context, double progress, Widget? child) {
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, distance * (1 - progress)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class MeadowSeasonChoices extends StatelessWidget {
  const MeadowSeasonChoices({
    super.key,
    required this.pick,
    required this.compact,
    required this.onPick,
  });

  final SeasonPick pick;
  final bool compact;
  final ValueChanged<SeasonPick> onPick;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int index = 0; index < SeasonPick.values.length; index++)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : 2),
            child: MeadowTimeRow(
              label: meadowSeasonChoiceLabel(SeasonPick.values[index]),
              compact: compact,
              height: compact ? null : meadowSeasonTarget,
              selectedFill: meadowRowChosen,
              selected: SeasonPick.values[index] == pick,
              onPressed: () => onPick(SeasonPick.values[index]),
            ),
          ),
      ],
    );
  }
}

class MeadowTimeRow extends StatelessWidget {
  const MeadowTimeRow({
    super.key,
    required this.label,
    this.sub,
    required this.selected,
    required this.onPressed,
    required this.compact,
    this.height,
    this.selectedFill = meadowRowSelected,
  });

  final String label;
  final String? sub;
  final double? height;
  final Color selectedFill;
  final bool selected;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.all(
      Radius.circular(compact ? 14 : 12),
    );
    final TextStyle name = compact
        ? const TextStyle(
            fontFamily: TypographyTokens.serif,
            fontSize: 17,
            fontWeight: FontWeight.w500,
            color: meadowCream,
          )
        : meadowSans(13);
    final TextStyle note = meadowSans(
      compact ? 12 : 11,
      opacity: 0.72,
      weight: FontWeight.w500,
    );
    final String? sub = this.sub;
    return Pressable(
      inMutuallyExclusiveGroup: true,
      label: sub == null ? label : '$label, $sub',
      selected: selected,
      onPressed: onPressed,
      surface: FocusRingSurface.dark,
      placement: FocusRingPlacement.edge,
      borderRadius: radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? selectedFill : meadowGlassWhite(hovered ? 0.1 : 0),
          borderRadius: radius,
        ),
        child: HoverFill(
          surface: FocusRingSurface.dark,
          hovered: hovered,
          borderRadius: radius,
          child: SizedBox(
            height: height ?? (compact ? meadowPhoneControlHeight : 36),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: name,
                    ),
                  ),
                  if (sub != null)
                    Text(sub, maxLines: 1, softWrap: false, style: note)
                  else if (selected)
                    MeadowGlyph(
                      path: _choiceCheck,
                      size: compact ? 16 : 14,
                      color: meadowCream,
                      stroke: 2.6,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle meadowHandStyle(double size) => TextStyle(
  fontFamily: TypographyTokens.accent,
  fontSize: size,
  fontWeight: FontWeight.w600,
  color: meadowKickerInk,
);
