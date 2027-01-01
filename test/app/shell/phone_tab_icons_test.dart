import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/shell/phone_bottom_bar.dart';
import 'package:field_notes/app/shell/shell_destination.dart';
import 'package:field_notes/app/shell/sidebar_shell.dart';
import 'package:field_notes/design/icons/nav_icons.dart';
import 'package:field_notes/features/garden/model/year_meadow_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app_shell_harness.dart';
import '../../support/tooltip_finder.dart';

const Size _phone = Size(384, 832);
const Size _desktop = Size(1280, 800);

final Finder _bar = find.byType(PhoneBottomBar);

Finder _tab(ShellDestination destination) =>
    find.byKey(ValueKey<String>('tab-${destination.name}'));

Finder _rail(ShellDestination destination) =>
    find.byKey(ValueKey<String>('rail-${destination.name}'));

Future<void> _pumpPhone(WidgetTester tester, {int? needsPick}) => pumpShell(
  tester,
  const AppShell(),
  platform: TargetPlatform.android,
  surface: _phone,
  overrides: <Override>[meadowNeedsPickProvider.overrideWithValue(needsPick)],
);

String? _labelOf(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).getSemanticsData().label;

void main() {
  testWidgets('the phone tab bar shows centred icons with no words', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _pumpPhone(tester);

    for (final ShellDestination destination in ShellDestination.primary) {
      expect(
        find.descendant(of: _bar, matching: find.text(destination.label)),
        findsNothing,
        reason: destination.label,
      );
      expect(_labelOf(tester, _tab(destination)), destination.label);
      final Finder icon = find.descendant(
        of: _tab(destination),
        matching: find.byType(NavIcon),
      );
      expect(icon, findsOneWidget, reason: destination.label);
      expect(tester.widget<NavIcon>(icon).size, 25);
      expect(tester.getSize(icon), const Size.square(25));
      final Offset iconCentre = tester.getCenter(icon);
      final Offset tabCentre = tester.getCenter(_tab(destination));
      expect(iconCentre.dx, closeTo(tabCentre.dx, 0.5));
      expect(iconCentre.dy, closeTo(tabCentre.dy, 0.5));
    }

    expect(findTooltip('Meadow'), findsOneWidget);
    expect(find.text('Meadow'), findsNothing);
    await tester.longPress(_tab(ShellDestination.garden));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Meadow'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets(
    'the Meadow tab carries the coral dot while the year needs a meadow',
    (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final Finder meadowTab = _tab(ShellDestination.garden);
      final Finder dot = find.descendant(
        of: meadowTab,
        matching: find.byKey(settingsBadgeKey),
      );

      await _pumpPhone(tester, needsPick: 2027);
      expect(dot, findsOneWidget);
      expect(_labelOf(tester, meadowTab), 'Meadow, 2027 needs a meadow');
      expect(
        find.descendant(
          of: _tab(ShellDestination.today),
          matching: find.byKey(settingsBadgeKey),
        ),
        findsNothing,
      );

      await tester.pumpWidget(const SizedBox());
      await _pumpPhone(tester);
      expect(dot, findsNothing);
      expect(_labelOf(tester, meadowTab), 'Meadow');
      semantics.dispose();
    },
  );

  testWidgets('the sidebar Meadow carries the same dot', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpShell(
      tester,
      const AppShell(),
      surface: _desktop,
      overrides: <Override>[meadowNeedsPickProvider.overrideWithValue(2027)],
    );

    final Finder meadowRow = _rail(ShellDestination.garden);
    expect(
      find.descendant(of: meadowRow, matching: find.byKey(settingsBadgeKey)),
      findsOneWidget,
    );
    expect(_labelOf(tester, meadowRow), 'Meadow, 2027 needs a meadow');
    expect(
      find.descendant(
        of: _rail(ShellDestination.calendar),
        matching: find.byKey(settingsBadgeKey),
      ),
      findsNothing,
    );
    semantics.dispose();
  });
}
