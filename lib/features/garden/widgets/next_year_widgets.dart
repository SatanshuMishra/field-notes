import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/features/garden/widgets/garden_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/garden/widgets/year_badge.dart';
import 'package:material_ui/material_ui.dart';

const ValueKey<String> yearCornerKey = ValueKey<String>('year-corner');
const double yearCircleSize = yearBadgeSize;

const BorderRadius _yearCircleRadius = BorderRadius.all(
  Radius.circular(yearCircleSize / 2),
);
const double _replayGlyph = 18;
const double _markGap = 3;

String nextYearCircleLabel(int year) => 'A meadow for $year';

String yearReplayLabel(int year) => 'Replay $year';

class YearCircleButton extends StatelessWidget {
  const YearCircleButton.nextYear({
    super.key,
    required this.year,
    required this.quiet,
    required this.onPressed,
  }) : replay = false;

  const YearCircleButton.replay({
    super.key,
    required this.year,
    required this.onPressed,
  }) : replay = true,
       quiet = true;

  final int year;
  final bool replay;
  final bool quiet;
  final VoidCallback onPressed;

  String get label =>
      replay ? yearReplayLabel(year) : nextYearCircleLabel(year);

  @override
  Widget build(BuildContext context) {
    final String label = this.label;
    if (!replay) {
      return MeadowChromeBlock(
        child: Pressable(
          key: yearCornerKey,
          label: label,
          tooltip: label,
          onPressed: onPressed,
          surface: FocusRingSurface.dark,
          shape: HoverShape.circle,
          borderRadius: _yearCircleRadius,
          paintsHover: false,
          child: YearBadge(year: year, quiet: quiet),
        ),
      );
    }
    final Widget content = Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const CustomPaint(
            size: Size.square(_replayGlyph),
            painter: MeadowPlayGlyphPainter(
              glyph: MeadowPlayGlyph.replay,
              color: meadowCream,
            ),
          ),
          const SizedBox(height: _markGap),
          Text(
            '$year',
            maxLines: 1,
            softWrap: false,
            style: meadowSans(
              12,
              weight: FontWeight.w700,
            ).copyWith(height: 1, letterSpacing: 0.2),
          ),
        ],
      ),
    );
    return MeadowChromeBlock(
      child: Pressable(
        key: yearCornerKey,
        label: label,
        tooltip: label,
        onPressed: onPressed,
        surface: FocusRingSurface.dark,
        shape: HoverShape.circle,
        borderRadius: _yearCircleRadius,
        paintsHover: false,
        builder: (BuildContext context, bool hovered) => SizedBox.square(
          dimension: yearCircleSize,
          child: HoverFill(
            hovered: hovered,
            surface: FocusRingSurface.dark,
            shape: HoverShape.circle,
            borderRadius: _yearCircleRadius,
            child: GlassSurface(
              tone: GlassTone.scene,
              borderRadius: _yearCircleRadius,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
