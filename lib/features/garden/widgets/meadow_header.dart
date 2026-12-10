import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/field_notes_colors.dart';
import 'package:field_notes/design/tokens/typography.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/widgets/garden_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:flutter/material.dart';

const String meadowBackLabel = 'Your meadow this year';
const String meadowBackCompactLabel = 'This year';
const String meadowFullScreenLabel = 'Full screen';
const String meadowExitFullScreenLabel = 'Exit full screen';
const String meadowDetailsLabel = 'Your year, day by day';
const String meadowTimeButtonLabel = 'Time of day';
const ValueKey<String> meadowTitleKey = ValueKey<String>('meadow-title');
const ValueKey<String> meadowTitleBlockKey = ValueKey<String>(
  'meadow-title-block',
);
const ValueKey<String> meadowDockKey = ValueKey<String>('meadow-dock');
const ValueKey<String> meadowTimeButtonKey = ValueKey<String>(
  'meadow-time-button',
);
const ValueKey<String> meadowDetailsButtonKey = ValueKey<String>(
  'meadow-details-button',
);
const ValueKey<String> meadowFullScreenButtonKey = ValueKey<String>(
  'meadow-full-screen-button',
);
const ValueKey<String> meadowThisYearButtonKey = ValueKey<String>(
  'meadow-this-year-button',
);

const double meadowSkyDarkAt = 0.45;
const double meadowBackLinkExtent = 32;
const double _phoneTitleSize = 27;
const double _deskTitleSize = 32;
const BorderRadius _backLinkRadius = BorderRadius.all(
  Radius.circular(meadowBackLinkExtent / 2),
);
const List<Shadow> _dayTitleShadows = <Shadow>[
  Shadow(color: Color.fromRGBO(255, 248, 236, 0.8), blurRadius: 12),
  Shadow(color: Color.fromRGBO(255, 248, 236, 0.55), blurRadius: 3),
];
const List<BoxShadow> _dayTitleHaze = <BoxShadow>[
  BoxShadow(
    color: Color.fromRGBO(255, 248, 236, 0.85),
    blurRadius: 24,
    spreadRadius: 6,
  ),
];
const BorderRadius _dayTitleHazeRadius = BorderRadius.all(Radius.circular(24));
const List<Shadow> _nightTitleShadows = <Shadow>[
  Shadow(
    color: Color.fromRGBO(0, 0, 0, 0.38),
    offset: Offset(0, 1),
    blurRadius: 2,
  ),
  Shadow(color: Color.fromRGBO(0, 0, 0, 0.42), blurRadius: 14),
];

final Path meadowBackChevron = Path()
  ..moveTo(15, 5)
  ..lineTo(8, 12)
  ..lineTo(15, 19);

final Path meadowNextChevron = Path()
  ..moveTo(9, 5)
  ..lineTo(16, 12)
  ..lineTo(9, 19);

final Path meadowExpandCorners = Path()
  ..moveTo(4, 9)
  ..lineTo(4, 4)
  ..lineTo(9, 4)
  ..moveTo(20, 9)
  ..lineTo(20, 4)
  ..lineTo(15, 4)
  ..moveTo(4, 15)
  ..lineTo(4, 20)
  ..lineTo(9, 20)
  ..moveTo(20, 15)
  ..lineTo(20, 20)
  ..lineTo(15, 20);

final Path meadowCollapseCorners = Path()
  ..moveTo(9, 4)
  ..lineTo(9, 9)
  ..lineTo(4, 9)
  ..moveTo(15, 4)
  ..lineTo(15, 9)
  ..lineTo(20, 9)
  ..moveTo(9, 20)
  ..lineTo(9, 15)
  ..lineTo(4, 15)
  ..moveTo(15, 20)
  ..lineTo(15, 15)
  ..lineTo(20, 15);

final Path meadowFourSquares = Path()
  ..addRRect(RRect.fromLTRBR(3.5, 4, 10.5, 11, const Radius.circular(1.5)))
  ..addRRect(RRect.fromLTRBR(13.5, 4, 20.5, 11, const Radius.circular(1.5)))
  ..addRRect(RRect.fromLTRBR(3.5, 14, 10.5, 21, const Radius.circular(1.5)))
  ..addRRect(RRect.fromLTRBR(13.5, 14, 20.5, 21, const Radius.circular(1.5)));

final Path meadowCross = Path()
  ..moveTo(6, 6)
  ..lineTo(18, 18)
  ..moveTo(18, 6)
  ..lineTo(6, 18);

class MeadowGlyph extends StatelessWidget {
  const MeadowGlyph({
    super.key,
    required this.path,
    required this.size,
    this.color = meadowCream,
    this.stroke = 2,
  });

  final Path path;
  final double size;
  final Color color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: MeadowStrokePainter(path: path, color: color, stroke: stroke),
    );
  }
}

String meadowPageTitleOf({required bool study, required int year}) =>
    study ? 'your $year meadow' : 'your meadow';

bool meadowSkyIsDark(double night) => night >= meadowSkyDarkAt;

Color meadowTitleRose(double night) => meadowSkyIsDark(night)
    ? FieldNotesColors.dark.accentInk
    : FieldNotesColors.light.accentInk;

List<Shadow> meadowTitleShadows(double night) =>
    meadowSkyIsDark(night) ? _nightTitleShadows : _dayTitleShadows;

TextStyle meadowRoseTitleStyle(double size, {required double night}) =>
    TextStyle(
      fontFamily: TypographyTokens.accent,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.05,
      color: meadowTitleRose(night),
      shadows: meadowTitleShadows(night),
    );

class MeadowHeader extends StatelessWidget {
  const MeadowHeader({
    super.key,
    required this.compact,
    required this.mode,
    required this.year,
    this.night = 0,
    this.onBack,
  });

  final bool compact;
  final MeadowSceneMode mode;
  final int year;
  final double night;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final bool study = mode == MeadowSceneMode.study;
    final VoidCallback? back = onBack;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (!compact && study && back != null) ...<Widget>[
          MeadowBackLink(onPressed: back),
          const SizedBox(height: 4),
        ],
        IgnorePointer(
          child: MeadowTitle(
            compact: compact,
            study: study,
            year: year,
            night: night,
          ),
        ),
      ],
    );
  }
}

class MeadowTitle extends StatelessWidget {
  const MeadowTitle({
    super.key,
    required this.compact,
    required this.study,
    required this.year,
    this.night = 0,
  });

  final bool compact;
  final bool study;
  final int year;
  final double night;

  @override
  Widget build(BuildContext context) {
    final Widget title = Text(
      meadowPageTitleOf(study: study, year: year),
      key: meadowTitleKey,
      style: meadowRoseTitleStyle(
        compact ? _phoneTitleSize : _deskTitleSize,
        night: night,
      ),
    );
    return Semantics(
      header: true,
      child: meadowSkyIsDark(night)
          ? title
          : DecoratedBox(
              decoration: const BoxDecoration(
                borderRadius: _dayTitleHazeRadius,
                boxShadow: _dayTitleHaze,
              ),
              child: title,
            ),
    );
  }
}

class MeadowBackLink extends StatelessWidget {
  const MeadowBackLink({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: meadowBackLabel,
      iconOnly: true,
      onPressed: onPressed,
      surface: FocusRingSurface.dark,
      shape: HoverShape.circle,
      borderRadius: _backLinkRadius,
      child: SizedBox.square(
        dimension: meadowBackLinkExtent,
        child: Center(
          child: MeadowGlyph(
            path: meadowBackChevron,
            size: 16,
            color: meadowCreamAt(0.95),
            stroke: 2.4,
          ),
        ),
      ),
    );
  }
}
