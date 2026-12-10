import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/format/clock_format.dart';
import 'package:field_notes/design/icons/glyph_cross_fade.dart';
import 'package:field_notes/design/icons/meadow_glyphs.dart'
    show meadowReplayArrow;
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/today/today_date.dart';

import '../sky/sky_astronomy.dart';
import '../sky/sky_time.dart';

const String meadowPlayTheDayLabel = 'Play the day';
const String meadowPauseLabel = 'Pause';
const String meadowNowLabel = 'Now';
const double meadowDockPillHeight = 40;

const BorderRadius _pillRadius = BorderRadius.all(Radius.circular(20));
const BorderRadius _roundRadius = BorderRadius.all(
  Radius.circular(meadowDockPillHeight / 2),
);
const double _ringInset = 3;
const double _ringStroke = 2;
const double _ringTrackAlpha = 0.25;
const double _replayStroke = 2.4;
const double _glyphGap = 7;

String _eventTime(BuildContext context, SkyEvent event) =>
    formatClock(context, TimeOfDay.fromDateTime(event.instant.toLocal()));

String? gardenSunEventLabel(BuildContext context, SkyEvent? event) =>
    event == null
    ? null
    : '${event.isRise ? 'sunrise' : 'sunset'} ${_eventTime(context, event)}';

String? gardenMoonEventLabel(BuildContext context, SkyEvent? event) =>
    event == null
    ? null
    : '${event.isRise ? 'moonrise' : 'moonset'} ${_eventTime(context, event)}';

String gardenClockLabel(BuildContext context, SkyMoment moment) {
  final String time = formatClock(
    context,
    TimeOfDay.fromDateTime(moment.instant.toLocal()),
  );
  if (!moment.shifted) {
    return time;
  }
  final String weekday = shortWeekdayLabel(moment.instant);
  final String date = shortMonthDayLabel(moment.instant);
  return '$weekday $date · $time';
}

class GardenSkyClock extends StatelessWidget {
  const GardenSkyClock({
    super.key,
    required this.moment,
    this.sunEvent,
    this.onNow,
    this.onFastForward,
  });

  final SkyMoment moment;
  final SkyEvent? sunEvent;
  final VoidCallback? onNow;
  final VoidCallback? onFastForward;

  @override
  Widget build(BuildContext context) {
    final String clock = gardenClockLabel(context, moment);
    final String? sun = gardenSunEventLabel(context, sunEvent);
    final VoidCallback? now = onNow;
    final VoidCallback? play = onFastForward;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                clock,
                maxLines: 1,
                softWrap: false,
                style: meadowSans(13).copyWith(height: 1.15),
              ),
              if (sun != null)
                Text(
                  sun,
                  maxLines: 1,
                  softWrap: false,
                  style: meadowSans(
                    10.5,
                    weight: FontWeight.w400,
                  ).copyWith(height: 1.15),
                ),
            ],
          ),
        ),
        if (now != null && moment.shifted)
          MeadowDockPill(label: meadowNowLabel, onPressed: now),
        if (play != null)
          MeadowDockPill(
            label: moment.fastForwarding
                ? meadowPauseLabel
                : meadowPlayTheDayLabel,
            glyph: moment.fastForwarding
                ? MeadowPlayGlyph.pause
                : MeadowPlayGlyph.play,
            onPressed: play,
          ),
      ],
    );
  }
}

enum MeadowPlayGlyph { play, pause, replay, planting }

class MeadowDockPill extends StatelessWidget {
  const MeadowDockPill({
    super.key,
    required this.label,
    required this.onPressed,
    this.text,
    this.glyph,
    this.caret = false,
    this.filled = false,
    this.tooltip,
    this.semanticValue,
    this.fontSize = 12.5,
    this.progress = 0,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? text;
  final MeadowPlayGlyph? glyph;
  final bool caret;
  final bool filled;
  final String? tooltip;
  final String? semanticValue;
  final double fontSize;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final Color ink = filled ? Palette.onAccent : meadowCream;
    final MeadowPlayGlyph? glyph = this.glyph;
    if (glyph != null) {
      return _iconOnly(context, glyph, ink);
    }
    final Widget content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: meadowDockPillHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              text ?? label,
              maxLines: 1,
              softWrap: false,
              style: meadowSans(fontSize).copyWith(color: ink),
            ),
            if (caret) ...<Widget>[
              const SizedBox(width: _glyphGap),
              CustomPaint(
                size: const Size.square(12),
                painter: MeadowStrokePainter(
                  path: meadowCaretUp,
                  color: ink,
                  stroke: 2.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Pressable(
      label: label,
      value: semanticValue,
      tooltip: tooltip,
      onPressed: onPressed,
      surface: FocusRingSurface.dark,
      shape: HoverShape.pill,
      borderRadius: _pillRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => DecoratedBox(
        decoration: BoxDecoration(
          color: filled ? Palette.coral : meadowGlassWhite(hovered ? 0.12 : 0),
          borderRadius: _pillRadius,
          border: filled
              ? Border.all(
                  color: context.colors.line,
                  width: Shapes.outlineWidth,
                )
              : null,
        ),
        child: HoverFill(
          surface: FocusRingSurface.dark,
          hovered: hovered,
          borderRadius: _pillRadius,
          shape: HoverShape.pill,
          child: content,
        ),
      ),
    );
  }
}

extension on MeadowDockPill {
  Widget _iconOnly(BuildContext context, MeadowPlayGlyph glyph, Color ink) {
    return Pressable(
      label: label,
      value: semanticValue,
      tooltip: tooltip ?? label,
      iconOnly: true,
      onPressed: onPressed,
      surface: FocusRingSurface.dark,
      shape: HoverShape.circle,
      borderRadius: _roundRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => DecoratedBox(
        decoration: BoxDecoration(
          color: filled ? Palette.coral : meadowGlassWhite(hovered ? 0.12 : 0),
          shape: BoxShape.circle,
          border: filled
              ? Border.all(
                  color: context.colors.line,
                  width: Shapes.outlineWidth,
                )
              : null,
        ),
        child: HoverFill(
          surface: FocusRingSurface.dark,
          hovered: hovered,
          borderRadius: _roundRadius,
          shape: HoverShape.circle,
          child: SizedBox.square(
            dimension: meadowDockPillHeight,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                if (glyph == MeadowPlayGlyph.planting)
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(_ringInset),
                      child: CustomPaint(
                        painter: MeadowRingPainter(
                          progress: progress,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                GlyphCrossFade(
                  child: CustomPaint(
                    key: ValueKey<MeadowPlayGlyph>(glyph),
                    size: Size.square(glyph == MeadowPlayGlyph.play ? 13 : 14),
                    painter: MeadowPlayGlyphPainter(glyph: glyph, color: ink),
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

class MeadowRingPainter extends CustomPainter {
  const MeadowRingPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect ring = (Offset.zero & size).deflate(_ringStroke / 2);
    canvas.drawArc(
      ring,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = color.withValues(alpha: _ringTrackAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = _ringStroke,
    );
    canvas.drawArc(
      ring,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0, 1),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _ringStroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(MeadowRingPainter oldDelegate) =>
      progress != oldDelegate.progress || color != oldDelegate.color;
}

final Path meadowCaretUp = Path()
  ..moveTo(6, 15)
  ..lineTo(12, 9)
  ..lineTo(18, 15);

final Path meadowCaretDown = Path()
  ..moveTo(6, 9)
  ..lineTo(12, 15)
  ..lineTo(18, 9);

class MeadowStrokePainter extends CustomPainter {
  const MeadowStrokePainter({
    required this.path,
    required this.color,
    required this.stroke,
  });

  final Path path;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MeadowStrokePainter oldDelegate) =>
      !identical(oldDelegate.path, path) ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}

class MeadowPlayGlyphPainter extends CustomPainter {
  const MeadowPlayGlyphPainter({required this.glyph, required this.color});

  final MeadowPlayGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24;
    final Paint fill = Paint()..color = color;
    canvas.save();
    canvas.scale(scale);
    switch (glyph) {
      case MeadowPlayGlyph.play:
        canvas.drawPath(
          Path()
            ..moveTo(3, 5.5)
            ..lineTo(12, 12)
            ..lineTo(3, 18.5)
            ..close()
            ..moveTo(12, 5.5)
            ..lineTo(21, 12)
            ..lineTo(12, 18.5)
            ..close(),
          fill,
        );
      case MeadowPlayGlyph.pause:
        canvas.drawRRect(
          RRect.fromLTRBR(6, 5, 10, 19, const Radius.circular(1)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromLTRBR(14, 5, 18, 19, const Radius.circular(1)),
          fill,
        );
      case MeadowPlayGlyph.replay:
      case MeadowPlayGlyph.planting:
        canvas.drawPath(
          meadowReplayArrow,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = _replayStroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MeadowPlayGlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph || color != oldDelegate.color;
}
