import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/features/settings/widgets/settings_phone_pages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/tooltip_finder.dart';

const Size _phone = Size(384, 832);
const double _minimumTarget = 48;

void main() {
  testWidgets('the settings back is an icon-only circle named as today', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final SemanticsHandle semantics = tester.ensureSemantics();
    int backs = 0;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.android),
        home: Scaffold(
          body: Center(
            child: SettingsBackPill(
              label: 'Settings',
              onPressed: () => backs++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder back = find.byType(SettingsBackPill);
    expect(
      find.descendant(of: back, matching: find.byType(Text)),
      findsNothing,
    );
    expect(
      tester.getSemantics(back),
      isSemantics(
        label: settingsBackLabel('Settings'),
        isButton: true,
        hasTapAction: true,
      ),
    );
    final Size target = tester.getSize(back);
    expect(target.width, greaterThanOrEqualTo(_minimumTarget));
    expect(target.height, greaterThanOrEqualTo(_minimumTarget));
    expect(target.width, target.height);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    await tester.longPress(back);
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(Overlay),
        matching: find.text(settingsBackLabel('Settings')),
      ),
      findsOneWidget,
    );
    expect(findTooltip(settingsBackLabel('Settings')), findsOneWidget);

    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(backs, 1);
    semantics.dispose();
  });
}
