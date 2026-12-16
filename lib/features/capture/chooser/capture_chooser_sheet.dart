import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/log_drawings/log_drawing.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture_route.dart';

const Key captureChooserTapeKey = ValueKey<String>('capture-chooser-tape');

Key captureChooserRowKey(EntryType type) =>
    ValueKey<String>('capture-chooser-row-${type.id}');

Key captureChooserDrawingKey(EntryType type) =>
    ValueKey<String>('capture-chooser-drawing-${type.id}');

const double _pageMaxWidth = 572;
const double _pageMargin = 16;
const double _pagePaddingTop = 26;
const double _pagePaddingHorizontal = 32;
const double _pagePaddingBottom = 35;
const double _pageTiltDegrees = -0.6;

const double _tapeOverhang = 12;
const Size _tapeSize = Size(104, 24);
const double _tapeTiltDegrees = -2.5;
const double _tapeAlpha = 0.9;
const double _tapeNotch = 0.03;

const double _drawingsGap = 24;
const double _drawingWidth = 150;
const double _drawingLabelGap = 6;
const double _drawingLabelSize = 24;
const double _drawingCaptionSize = 17;
const double _drawingLineHeight = 1.1;
const double _choiceGap = 4;
const double _choiceRunGap = 20;
const EdgeInsets _choicePadding = EdgeInsets.all(8);
const double _unavailableDrawingOpacity = 0.45;
const double _textProbe = 1;

const double _sheetPaddingTop = 10;
const double _sheetPaddingHorizontal = 16;
const double _sheetPaddingBottom = 22;
const double _sheetRowsGap = 14;

const double _rowGap = 9;
const double _rowBorderWidth = 1.5;
const double _rowDrawingGap = 10;
const double _rowDrawingHeight = 28;
const double _rowPaddingVertical = 10;
const double _rowPaddingHorizontal = 15;
const double _rowCaptionLineHeight = 1.1;

const BorderRadius _rowRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusMd),
);

bool _textEnlarged(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(_textProbe) > _textProbe;

LogDrawingKind _drawingKindFor(EntryType type) => switch (type) {
  EntryType.text => LogDrawingKind.note,
  EntryType.voice => LogDrawingKind.voice,
  EntryType.video => LogDrawingKind.video,
};

String _semanticsLabel(CaptureOption option, String? unavailableLine) =>
    unavailableLine == null
    ? option.label
    : '${option.label}\n$unavailableLine';

class CaptureChooserSheet extends StatelessWidget {
  const CaptureChooserSheet({
    super.key,
    required this.availableTypes,
    required this.onOptionSelected,
    this.title = 'Capture a moment',
    this.unavailableLabel = 'Coming soon',
    this.maxWidth = _pageMaxWidth,
    this.layout = ShellLayout.sidebar,
  });

  final Set<EntryType> availableTypes;
  final ValueChanged<EntryType> onOptionSelected;
  final String title;
  final String unavailableLabel;
  final double maxWidth;
  final ShellLayout layout;

  bool get _isSheet => layout == ShellLayout.bottomBar;

  @override
  Widget build(BuildContext context) {
    return _isSheet ? _buildSheet(context) : _buildPanel(context);
  }

  Widget _buildPanel(BuildContext context) {
    final bool textEnlarged = _textEnlarged(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: _pageMargin,
          vertical: _pageMargin + _tapeOverhang,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: StickerCard(
            surface: context.colors.cardBright,
            padding: EdgeInsets.zero,
            rotationDegrees: textEnlarged ? 0 : _pageTiltDegrees,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    _pagePaddingHorizontal,
                    _pagePaddingTop,
                    _pagePaddingHorizontal,
                    _pagePaddingBottom,
                  ),
                  child: _buildPageBody(context),
                ),
                Positioned(
                  top: -_tapeOverhang,
                  left: 0,
                  right: 0,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: _PageTape(tilted: !textEnlarged),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSheet(BuildContext context) {
    return PhoneSheet(
      color: context.colors.panelTop,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _sheetPaddingHorizontal,
          _sheetPaddingTop,
          _sheetPaddingHorizontal,
          _sheetPaddingBottom,
        ),
        child: _buildSheetBody(context),
      ),
    );
  }

  String? _unavailableLineFor(CaptureOption option) =>
      availableTypes.contains(option.type) ? null : unavailableLabel;

  Widget _buildPageBody(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: context.textStyles.title,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: _drawingsGap),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: _choiceGap,
          runSpacing: _choiceRunGap,
          children: <Widget>[
            for (final CaptureOption option in captureOptions)
              _CaptureDrawingChoice(
                option: option,
                unavailableLine: _unavailableLineFor(option),
                onSelected: onOptionSelected,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSheetBody(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: context.textStyles.sectionSerif,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: _sheetRowsGap),
        for (final (int index, CaptureOption option)
            in captureOptions.indexed) ...<Widget>[
          if (index > 0) const SizedBox(height: _rowGap),
          _CaptureOptionRow(
            option: option,
            unavailableLine: _unavailableLineFor(option),
            onSelected: onOptionSelected,
          ),
        ],
      ],
    );
  }
}

class _CaptureDrawingChoice extends StatelessWidget {
  const _CaptureDrawingChoice({
    required this.option,
    required this.unavailableLine,
    required this.onSelected,
  });

  final CaptureOption option;
  final String? unavailableLine;
  final ValueChanged<EntryType> onSelected;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final TextStyle hand = context.textStyles.accent.copyWith(
      height: _drawingLineHeight,
    );
    final String? reason = unavailableLine;
    final bool available = reason == null;
    return Pressable(
      key: captureChooserRowKey(option.type),
      label: _semanticsLabel(option, reason),
      onPressed: available ? () => onSelected(option.type) : null,
      borderRadius: _rowRadius,
      child: Padding(
        padding: _choicePadding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: _drawingWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Opacity(
                opacity: available ? 1 : _unavailableDrawingOpacity,
                child: LogDrawing(
                  key: captureChooserDrawingKey(option.type),
                  kind: _drawingKindFor(option.type),
                  cut: LogDrawingCut.large,
                  width: _drawingWidth,
                ),
              ),
              const SizedBox(height: _drawingLabelGap),
              Text(
                option.label,
                textAlign: TextAlign.center,
                style: hand.copyWith(
                  fontSize: _drawingLabelSize,
                  fontWeight: FontWeight.w700,
                  color: available ? colors.ink : colors.muted,
                ),
              ),
              if (reason != null)
                Text(
                  reason,
                  textAlign: TextAlign.center,
                  style: hand.copyWith(
                    fontSize: _drawingCaptionSize,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptureOptionRow extends StatelessWidget {
  const _CaptureOptionRow({
    required this.option,
    required this.unavailableLine,
    required this.onSelected,
  });

  final CaptureOption option;
  final String? unavailableLine;
  final ValueChanged<EntryType> onSelected;

  bool get _isPrimary => option.type == EntryType.text;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final FieldNotesTextStyles textStyles = context.textStyles;
    final FieldNotesShadows shadows = context.shadows;
    final String? reason = unavailableLine;
    final bool available = reason == null;
    final Color foreground = _isPrimary ? Palette.onAccent : colors.ink;
    final TextStyle reasonStyle = textStyles.subtitleAccent.copyWith(
      height: _rowCaptionLineHeight,
    );
    return Pressable(
      key: captureChooserRowKey(option.type),
      label: _semanticsLabel(option, reason),
      onPressed: available ? () => onSelected(option.type) : null,
      borderRadius: _rowRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => HoverFill(
        hovered: hovered,
        surface: _isPrimary ? FocusRingSurface.dark : FocusRingSurface.light,
        borderRadius: _rowRadius,
        child: Container(
          decoration: BoxDecoration(
            color: _isPrimary ? Palette.coral : colors.cardWarm,
            border: Border.all(color: colors.line, width: _rowBorderWidth),
            borderRadius: _rowRadius,
            boxShadow: _isPrimary ? shadows.emphasis : shadows.cardDefault,
          ),
          padding: const EdgeInsets.symmetric(
            vertical: _rowPaddingVertical,
            horizontal: _rowPaddingHorizontal,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Opacity(
                opacity: available ? 1 : _unavailableDrawingOpacity,
                child: LogDrawing(
                  key: captureChooserDrawingKey(option.type),
                  kind: _drawingKindFor(option.type),
                  cut: _isPrimary
                      ? LogDrawingCut.smallOnRose
                      : LogDrawingCut.small,
                  height: _rowDrawingHeight,
                ),
              ),
              const SizedBox(width: _rowDrawingGap),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      option.label,
                      style: textStyles.labelSans.copyWith(
                        fontWeight: FontWeight.w600,
                        color: available ? foreground : colors.muted,
                      ),
                    ),
                    if (reason != null)
                      Text(
                        reason,
                        style: _isPrimary
                            ? reasonStyle.copyWith(color: Palette.onAccent)
                            : reasonStyle,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageTape extends StatelessWidget {
  const _PageTape({required this.tilted});

  final bool tilted;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      key: captureChooserTapeKey,
      angle: tilted ? _tapeTiltDegrees * math.pi / 180 : 0,
      child: SizedBox.fromSize(
        size: _tapeSize,
        child: CustomPaint(
          painter: _TapePainter(
            context.colors.waveLight.withValues(alpha: _tapeAlpha),
          ),
        ),
      ),
    );
  }
}

class _TapePainter extends CustomPainter {
  const _TapePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double notch = size.width * _tapeNotch;
    final double width = size.width;
    final double height = size.height;
    final Path strip = Path()
      ..addPolygon(<Offset>[
        Offset.zero,
        Offset(width, 0),
        Offset(width - notch, height * 0.25),
        Offset(width, height * 0.5),
        Offset(width - notch, height * 0.75),
        Offset(width, height),
        Offset(0, height),
        Offset(notch, height * 0.75),
        Offset(0, height * 0.5),
        Offset(notch, height * 0.25),
      ], true);
    canvas.drawPath(strip, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TapePainter oldDelegate) => oldDelegate.color != color;
}
