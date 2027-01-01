import 'package:field_notes/design/feedback/toast.dart';
import 'package:field_notes/design/tokens/field_notes_colors.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_picker_page.dart';
import 'package:field_notes/features/garden/widgets/meadow_tabs.dart';
import 'package:field_notes/features/garden/widgets/meadow_year_picker.dart';
import 'package:field_notes/features/garden/widgets/next_year_widgets.dart';
import 'package:field_notes/features/garden/widgets/year_badge.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../settings/support/fake_settings_repository.dart';
import 'support/garden_harness.dart';

const int _meadowKey = 24601;
const Size _phone = Size(384, 832);
const Size _desktop = Size(1280, 800);

Future<void> _pumpMeadow(
  WidgetTester tester, {
  required DateTime now,
  required FakeSettingsRepository settings,
  required TargetPlatform platform,
  Size? window,
}) async {
  final bool phone = platform == TargetPlatform.android;
  tester.view.physicalSize = window ?? (phone ? _phone : _desktop);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = platform;
  final SkyLocation location = resolveSkyLocation(null, now.timeZoneOffset);
  final List<Day> days = <Day>[
    for (int day = 1; day < now.day; day++)
      dayOf(
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}',
        mood: Mood.happy,
      ),
  ];
  await tester.pumpWidget(
    gardenHarness(
      const GardenScreen(),
      platform: platform,
      overrides: <Override>[
        settingsRepositoryProvider.overrideWithValue(settings),
        journalSettingChangesProvider.overrideWith(
          (Ref ref) =>
              Stream<Map<String, String>>.value(const <String, String>{}),
        ),
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(days),
        ),
        journalEntryCountsProvider.overrideWith(
          (Ref ref) => Stream<Map<String, int>>.value(<String, int>{
            for (final Day day in days) day.date: 1,
          }),
        ),
        meadowKeyProvider.overrideWith(
          (Ref ref) => Future<int>.value(_meadowKey),
        ),
        skyClockProvider.overrideWithValue(() => now),
        skyLocationProvider.overrideWith((Ref ref) async => location),
      ],
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 8; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
  debugDefaultTargetPlatformOverride = null;
}

Finder _corner() => find.byKey(yearCornerKey);

YearBadge _badge(WidgetTester tester) => tester.widget<YearBadge>(
  find.descendant(of: _corner(), matching: find.byType(YearBadge)),
);

Color? _titleColour(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(meadowTitleKey)).style?.color;

void main() {
  testWidgets('from December 25 the meadow shows the 2027 taped label', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _pumpMeadow(
      tester,
      now: DateTime(2026, 12, 25, 10),
      settings: FakeSettingsRepository(),
      platform: TargetPlatform.android,
    );
    expect(_corner(), findsOneWidget);
    expect(find.bySemanticsLabel('A meadow for 2027'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(YearBadge), matching: find.text('2027')),
      findsOneWidget,
    );
    expect(_badge(tester).quiet, isFalse);
    await _close(tester);

    await _pumpMeadow(
      tester,
      now: DateTime(2026, 12, 24, 10),
      settings: FakeSettingsRepository(),
      platform: TargetPlatform.android,
    );
    expect(_corner(), findsNothing);
    expect(find.bySemanticsLabel('A meadow for 2027'), findsNothing);
    await _close(tester);
    semantics.dispose();
  });

  testWidgets(
    'the 2027 button opens the picker and Keep returns with Kept for 2027',
    (WidgetTester tester) async {
      final FakeSettingsRepository settings = FakeSettingsRepository();
      await _pumpMeadow(
        tester,
        now: DateTime(2026, 12, 25, 10),
        settings: settings,
        platform: TargetPlatform.android,
      );
      await tester.tap(_corner());
      await _settle(tester);
      expect(
        tester.widget<MeadowPickerPage>(find.byType(MeadowPickerPage)).year,
        2027,
      );

      await tester.tap(find.byKey(meadowPickerKeepKey));
      await _settle(tester);
      expect(find.byType(MeadowPickerPage), findsNothing);
      expect(find.byType(MeadowPickerPage), findsNothing);
      expect(find.text('Kept for 2027'), findsOneWidget);
      expect((await settings.yearLands()).containsKey(2027), isTrue);
      expect(_badge(tester).quiet, isTrue);
      dismissTransientToast();
      await _close(tester);
    },
  );

  testWidgets('Your meadows lists 2027 and opens the same picker', (
    WidgetTester tester,
  ) async {
    await _pumpMeadow(
      tester,
      now: DateTime(2026, 12, 25, 10),
      settings: FakeSettingsRepository(),
      platform: TargetPlatform.macOS,
    );
    await tester.tap(find.byKey(meadowYearPickerButtonKey));
    await _settle(tester);
    final Finder row = find.byKey(meadowYearRowKey(2027));
    expect(
      find.descendant(of: row, matching: find.text('2027')),
      findsOneWidget,
    );

    await tester.tap(row);
    await _settle(tester);
    expect(
      tester.widget<MeadowPickerPage>(find.byType(MeadowPickerPage)).year,
      2027,
    );
    await _close(tester);
  });

  testWidgets('the meadow title is the rose of the app and follows the sky', (
    WidgetTester tester,
  ) async {
    await _pumpMeadow(
      tester,
      now: DateTime(2026, 6, 10, 12),
      settings: FakeSettingsRepository(),
      platform: TargetPlatform.android,
    );
    expect(find.text('your meadow'), findsOneWidget);
    expect(_titleColour(tester), FieldNotesColors.light.accentInk);
    await _close(tester);

    await _pumpMeadow(
      tester,
      now: DateTime(2026, 6, 10, 23, 30),
      settings: FakeSettingsRepository(),
      platform: TargetPlatform.android,
    );
    expect(find.text('your meadow'), findsOneWidget);
    expect(_titleColour(tester), FieldNotesColors.dark.accentInk);
    await _close(tester);
  });

  testWidgets('the Mac panel tab reads Your year, day by day', (
    WidgetTester tester,
  ) async {
    await _pumpMeadow(
      tester,
      now: DateTime(2026, 6, 10, 12),
      settings: FakeSettingsRepository(),
      platform: TargetPlatform.macOS,
    );
    await tester.tap(find.byKey(meadowDetailsButtonKey));
    await _settle(tester);
    expect(
      find.descendant(
        of: find.byType(MeadowTabs),
        matching: find.text('Your year, day by day'),
      ),
      findsOneWidget,
    );
    await _close(tester);

    await _pumpMeadow(
      tester,
      now: DateTime(2026, 6, 10, 12),
      settings: FakeSettingsRepository(),
      platform: TargetPlatform.android,
    );
    await tester.tap(find.byKey(meadowDetailsButtonKey));
    await _settle(tester);
    expect(
      find.descendant(
        of: find.byType(MeadowTabs),
        matching: find.text('Day by day'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(MeadowTabs),
        matching: find.text('Your year, day by day'),
      ),
      findsNothing,
    );
    await _close(tester);
  });
}
