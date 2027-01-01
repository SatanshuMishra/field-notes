import 'package:material_ui/material_ui.dart';

import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';

import '../model/calendar_month.dart';
import 'calendar_chevron_button.dart';

const String calendarBrowseHint = '← → to browse · T for this week';

const double calendarHeaderTrailingReach =
    calendarMinTapTarget - calendarChevronButtonSize;

const double calendarHeaderWindowsChevronSize = 40;

double calendarHeaderChevronSize(TargetPlatform platform) =>
    platform == TargetPlatform.windows
    ? calendarHeaderWindowsChevronSize
    : calendarChevronButtonSize;

const double _hintGap = 16;
const double _actionGap = 8;
const double _chevronGap = 6;
const double _chevronRise = calendarMinTapTarget - calendarChevronButtonSize;
const double _titleCaretSize = 16;
const double _titleCaretGap = 4;
const EdgeInsets _titlePadding = EdgeInsets.symmetric(
  horizontal: 6,
  vertical: 4,
);
const EdgeInsets _thisWeekPadding = EdgeInsets.fromLTRB(10, 7, 12, 7);
const double _thisWeekArrowSize = 12;
const double _thisWeekArrowGap = 5;
const BorderRadius _titleRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusCell),
);
const BorderRadius _thisWeekRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusSm),
);

const TextStyle _hintStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 12,
  fontWeight: FontWeight.w400,
);

const TextStyle _thisWeekStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 12,
  fontWeight: FontWeight.w600,
  height: 1,
  color: Palette.onAccent,
);

class CalendarHeader extends StatelessWidget {
  const CalendarHeader({
    super.key,
    required this.month,
    required this.onPreviousMonth,
    required this.onNextMonth,
    this.currentMonth,
    this.onShowCurrentMonth,
    this.onOpenPicker,
    this.titleKey,
    this.thisWeekKey,
    this.pickerLink,
    this.titleFocusNode,
  });

  final MonthRef month;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final MonthRef? currentMonth;
  final VoidCallback? onShowCurrentMonth;
  final VoidCallback? onOpenPicker;
  final Key? titleKey;
  final Key? thisWeekKey;
  final LayerLink? pickerLink;
  final FocusNode? titleFocusNode;

  @override
  Widget build(BuildContext context) {
    final MonthRef? current = currentMonth;
    final VoidCallback? showCurrent = onShowCurrentMonth;
    final bool showThisWeek =
        current != null && showCurrent != null && current != month;
    final bool thisWeekPointsBack =
        current != null &&
        (month.year * 12 + month.month) > (current.year * 12 + current.month);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final FieldNotesColors colors = context.colors;
        final TextStyle titleStyle = context.textStyles.displaySerif;
        final TextScaler scaler = MediaQuery.textScalerOf(context);
        final TextDirection direction = Directionality.of(context);
        final double chevronSize = calendarHeaderChevronSize(
          Theme.of(context).platform,
        );
        final double actionsWidth =
            chevronSize * 2 +
            _chevronGap +
            calendarHeaderTrailingReach +
            (showThisWeek ? _actionGap + _thisWeekWidth(scaler, direction) : 0);
        final double titleWidth =
            _textWidth(month.title, titleStyle, scaler, direction) +
            _titlePadding.horizontal +
            _titleCaretGap +
            _titleCaretSize;
        final double hintWidth = _textWidth(
          calendarBrowseHint,
          _hintStyle,
          scaler,
          direction,
        );
        final bool showHint =
            constraints.maxWidth - titleWidth - actionsWidth - _hintGap * 2 >=
            hintWidth;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: EdgeInsets.only(left: _titlePadding.left),
                    child: Text(
                      'explore',
                      style: context.textStyles.pageEyebrowAccent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  CalendarTapArea(
                    reach: const EdgeInsets.only(top: calendarMinTapTarget),
                    child: _anchored(
                      _TitleButton(
                        key: titleKey,
                        title: month.title,
                        onPressed: onOpenPicker,
                        focusNode: titleFocusNode,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (showHint) ...<Widget>[
              const SizedBox(width: _hintGap),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  calendarBrowseHint,
                  maxLines: 1,
                  softWrap: false,
                  style: _hintStyle.copyWith(color: colors.muted),
                ),
              ),
              const SizedBox(width: _hintGap),
            ],
            if (showThisWeek) ...<Widget>[
              _ThisWeekButton(
                key: thisWeekKey,
                pointsBack: thisWeekPointsBack,
                onPressed: showCurrent,
              ),
              const SizedBox(width: _actionGap),
            ],
            CalendarChevronButton(
              direction: ChevronDirection.previous,
              semanticLabel: 'Previous month',
              onPressed: onPreviousMonth,
              size: chevronSize,
              reach: const EdgeInsets.fromLTRB(
                _actionGap,
                _chevronRise,
                _chevronGap,
                0,
              ),
            ),
            const SizedBox(width: _chevronGap),
            CalendarChevronButton(
              direction: ChevronDirection.next,
              semanticLabel: 'Next month',
              onPressed: onNextMonth,
              size: chevronSize,
              reach: const EdgeInsets.only(
                top: _chevronRise,
                right: calendarHeaderTrailingReach,
              ),
            ),
            const SizedBox(width: calendarHeaderTrailingReach),
          ],
        );
      },
    );
  }

  Widget _anchored(Widget child) {
    final LayerLink? link = pickerLink;
    if (link == null) {
      return child;
    }
    return CompositedTransformTarget(link: link, child: child);
  }

  static double _thisWeekWidth(TextScaler scaler, TextDirection direction) =>
      _thisWeekPadding.horizontal +
      Shapes.outlineWidth * 2 +
      _thisWeekArrowSize +
      _thisWeekArrowGap +
      _textWidth('This week', _thisWeekStyle, scaler, direction);

  static double _textWidth(
    String text,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
  }
}

class _TitleButton extends StatelessWidget {
  const _TitleButton({
    super.key,
    required this.title,
    this.onPressed,
    this.focusNode,
  });

  final String title;
  final VoidCallback? onPressed;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: 'Jump to a month',
      value: title,
      onPressed: onPressed,
      focusNode: focusNode,
      borderRadius: _titleRadius,
      child: Padding(
        padding: _titlePadding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: Text(title, style: context.textStyles.displaySerif),
            ),
            const SizedBox(width: _titleCaretGap),
            const CalendarChevronGlyph(
              direction: ChevronDirection.down,
              size: _titleCaretSize,
            ),
          ],
        ),
      ),
    );
  }
}

class _ThisWeekButton extends StatelessWidget {
  const _ThisWeekButton({
    super.key,
    required this.pointsBack,
    required this.onPressed,
  });

  final bool pointsBack;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: 'This week',
      onPressed: onPressed,
      borderRadius: _thisWeekRadius,
      surface: FocusRingSurface.light,
      paintsHover: false,
      ringsFace: true,
      builder: (BuildContext context, bool hovered) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: calendarMinTapTarget),
        child: Align(
          alignment: Alignment.bottomCenter,
          widthFactor: 1,
          heightFactor: 1,
          child: FocusRingFace(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Palette.coral,
                border: context.shadows.outline,
                borderRadius: _thisWeekRadius,
                boxShadow: context.shadows.control,
              ),
              child: HoverFill(
                hovered: hovered,
                surface: FocusRingSurface.dark,
                borderRadius: _thisWeekRadius,
                position: DecorationPosition.background,
                child: Padding(
                  padding: _thisWeekPadding,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox.square(
                        dimension: _thisWeekArrowSize,
                        child: CustomPaint(
                          painter: _ArrowPainter(pointsBack: pointsBack),
                        ),
                      ),
                      const SizedBox(width: _thisWeekArrowGap),
                      const Text('This week', style: _thisWeekStyle),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.pointsBack});

  final bool pointsBack;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Palette.onAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final double cy = size.height / 2;
    final double inset = size.width * 0.15;
    final double head = size.width * 0.32;
    final double tip = pointsBack ? inset : size.width - inset;
    final double tail = pointsBack ? size.width - inset : inset;
    final double back = pointsBack ? tip + head : tip - head;
    final Path path = Path()
      ..moveTo(tail, cy)
      ..lineTo(tip, cy)
      ..moveTo(back, cy - head)
      ..lineTo(tip, cy)
      ..lineTo(back, cy + head);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) =>
      oldDelegate.pointsBack != pointsBack;
}
