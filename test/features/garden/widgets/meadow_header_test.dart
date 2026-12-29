import 'package:field_notes/design/tokens/field_notes_colors.dart';
import 'package:field_notes/design/tokens/typography.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/sky/sky_astronomy.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/garden_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/garden_harness.dart';
import '../../../support/tooltip_finder.dart';

const Size _sidebarSurface = Size(1140, 900);
const Size _bottomBarSurface = Size(400, 860);

final DateTime _instant = DateTime.utc(2025, 5, 15, 18);

Future<void> _pump(
  WidgetTester tester,
  Widget header, {
  required Size surface,
  required bool compact,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    gardenHarness(
      ColoredBox(
        color: meadowGlassFill,
        child: Padding(padding: const EdgeInsets.all(16), child: header),
      ),
      platform: compact ? TargetPlatform.android : TargetPlatform.macOS,
    ),
  );
}

TextStyle _style(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!;

void main() {
  testWidgets("this year's header is your meadow in the rose of the sky", (
    WidgetTester tester,
  ) async {
    for (final (bool compact, Size surface, double night, Color rose)
        in <(bool, Size, double, Color)>[
          (false, _sidebarSurface, 0, FieldNotesColors.light.accentInk),
          (true, _bottomBarSurface, 0, FieldNotesColors.light.accentInk),
          (false, _sidebarSurface, 1, FieldNotesColors.dark.accentInk),
          (true, _bottomBarSurface, 0.45, FieldNotesColors.dark.accentInk),
          (true, _bottomBarSurface, 0.44, FieldNotesColors.light.accentInk),
        ]) {
      await _pump(
        tester,
        MeadowHeader(
          compact: compact,
          mode: MeadowSceneMode.page,
          year: 2025,
          night: night,
        ),
        surface: surface,
        compact: compact,
      );

      expect(find.text('your meadow'), findsOneWidget);
      expect(find.text('Every day, a bloom'), findsNothing);
      expect(find.textContaining('so far in'), findsNothing);
      expect(findTooltip(meadowBackLabel), findsNothing);

      final TextStyle title = _style(tester, 'your meadow');
      expect(title.fontFamily, TypographyTokens.accent);
      expect(title.fontSize, compact ? 27 : 32);
      expect(title.color!.toARGB32(), rose.toARGB32());
      expect(title.shadows, isNotEmpty);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets("a past year's header names its year and, on macOS, a way back", (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    int backs = 0;
    await _pump(
      tester,
      MeadowHeader(
        compact: false,
        mode: MeadowSceneMode.study,
        year: 2024,
        onBack: () => backs++,
      ),
      surface: _sidebarSurface,
      compact: false,
    );

    expect(find.text('your 2024 meadow'), findsOneWidget);
    expect(find.text('your meadow'), findsNothing);
    final Finder back = findTooltip(meadowBackLabel);
    expect(back, findsOneWidget);
    expect(find.bySemanticsLabel(meadowBackLabel), findsOneWidget);
    expect(
      tester.getTopLeft(back).dy,
      lessThan(tester.getTopLeft(find.text('your 2024 meadow')).dy),
    );
    expect(tester.getSize(back).width, tester.getSize(back).height);
    await tester.tap(back);
    await tester.pump();
    expect(backs, 1);

    await _pump(
      tester,
      MeadowHeader(
        compact: true,
        mode: MeadowSceneMode.study,
        year: 2024,
        onBack: () => backs++,
      ),
      surface: _bottomBarSurface,
      compact: true,
    );
    expect(find.text('your 2024 meadow'), findsOneWidget);
    expect(findTooltip(meadowBackLabel), findsNothing);
    expect(find.text(meadowBackCompactLabel), findsNothing);
    semantics.dispose();
  });

  testWidgets('keyboard focus on the way back wears the dark halo of the dock '
      'buttons', (WidgetTester tester) async {
    await _pump(
      tester,
      MeadowHeader(
        compact: false,
        mode: MeadowSceneMode.study,
        year: 2024,
        onBack: () {},
      ),
      surface: _sidebarSurface,
      compact: false,
    );
    expect(find.byKey(meadowFocusHaloKey), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.byKey(meadowFocusHaloKey), findsOneWidget);
    expect(
      tester.getRect(find.byKey(meadowFocusHaloKey)),
      tester.getRect(find.byType(MeadowBackLink)),
    );
  });

  testWidgets('the dock clock shows the time over its next sunrise or sunset', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      Center(
        child: GardenSkyClock(
          moment: SkyMoment(instant: _instant),
          sunEvent: SkyEvent(
            instant: DateTime.utc(2025, 5, 16, 3, 1),
            isRise: false,
          ),
        ),
      ),
      surface: _sidebarSurface,
      compact: false,
    );
    final BuildContext context = tester.element(find.byType(GardenSkyClock));
    final String clock = gardenClockLabel(
      context,
      SkyMoment(instant: _instant),
    );
    expect(find.text(clock), findsOneWidget);
    expect(_style(tester, clock).fontSize, 13);
    expect(_style(tester, clock).color!.toARGB32(), meadowCream.toARGB32());
    final Finder note = find.textContaining('sunset ');
    expect(note, findsOneWidget);
    final TextStyle noteStyle = tester.widget<Text>(note).style!;
    expect(noteStyle.fontSize, 10.5);
    expect(noteStyle.color!.a, 1);
    expect(
      tester.getTopLeft(note).dy,
      greaterThan(tester.getTopLeft(find.text(clock)).dy),
    );
    expect(find.text(meadowPlayTheDayLabel), findsNothing);
    expect(find.text(meadowNowLabel), findsNothing);
  });
}
