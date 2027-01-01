import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_study_controls.dart';
import 'package:field_notes/features/garden/widgets/meadow_year_picker.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../settings/support/fake_settings_repository.dart';
import '../support/garden_harness.dart';

final DateTime _noon = DateTime.utc(2026, 9, 28, 18);
final SkyLocation _edmonton = resolveSkyLocation(
  'America/Edmonton',
  const Duration(hours: -6),
);

const Map<String, Key> _dockButtons = <String, Key>{
  'back': meadowThisYearButtonKey,
  'year': meadowYearPickerButtonKey,
  'replay': meadowReplayKey,
  'details': meadowDetailsButtonKey,
  'full screen': meadowFullScreenButtonKey,
};

Future<void> _pumpPastYear(
  WidgetTester tester, {
  required Size size,
  required double textScale,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final FakeSettingsRepository settings = FakeSettingsRepository();
  await tester.pumpWidget(
    gardenHarness(
      const GardenScreen(),
      platform: TargetPlatform.android,
      settings: settings.watch(),
      overrides: <Override>[
        settingsRepositoryProvider.overrideWithValue(settings),
        journalSettingChangesProvider.overrideWith(
          (Ref ref) =>
              Stream<Map<String, String>>.value(const <String, String>{}),
        ),
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(<Day>[
            dayOf('2025-07-28', mood: Mood.calm),
            dayOf('2026-07-28', mood: Mood.calm),
          ]),
        ),
        journalEntryCountsProvider.overrideWith(
          (Ref ref) => Stream<Map<String, int>>.value(const <String, int>{}),
        ),
        meadowKeyProvider.overrideWith((Ref ref) => Future<int>.value(7)),
        skyClockProvider.overrideWithValue(() => _noon),
        skyLocationProvider.overrideWith((Ref ref) async => _edmonton),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
  await _tapAndSettle(tester, find.byKey(meadowYearPickerButtonKey));
  await _tapAndSettle(tester, find.text('2025').last);
  expect(find.byKey(meadowStudyPanelKey), findsOneWidget);
}

Future<void> _tapAndSettle(WidgetTester tester, Finder target) async {
  await tester.tap(target, warnIfMissed: false);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Map<String, Rect> _buttonRects(WidgetTester tester) => <String, Rect>{
  for (final MapEntry<String, Key> button in _dockButtons.entries)
    button.key: tester.getRect(find.byKey(button.value)),
};

const Map<String, Rect> _roomyDockRects = <String, Rect>{
  'back': Rect.fromLTRB(54.4, 750, 102.4, 798),
  'year': Rect.fromLTRB(110.4, 750, 188.6, 798),
  'replay': Rect.fromLTRB(196.6, 750, 244.6, 798),
  'details': Rect.fromLTRB(252.6, 750, 300.6, 798),
  'full screen': Rect.fromLTRB(308.6, 750, 356.6, 798),
};

Matcher _sameRectAs(Rect expected) => isA<Rect>()
    .having((Rect rect) => rect.left, 'left', closeTo(expected.left, 0.06))
    .having((Rect rect) => rect.top, 'top', closeTo(expected.top, 0.06))
    .having((Rect rect) => rect.right, 'right', closeTo(expected.right, 0.06))
    .having(
      (Rect rect) => rect.bottom,
      'bottom',
      closeTo(expected.bottom, 0.06),
    );

Matcher _liesWithin(Rect bounds) => predicate<Rect>(
  (Rect rect) =>
      rect.left >= bounds.left - 0.01 &&
      rect.top >= bounds.top - 0.01 &&
      rect.right <= bounds.right + 0.01 &&
      rect.bottom <= bounds.bottom + 0.01,
  'lies within $bounds',
);

void main() {
  for (final double textScale in const <double>[1, 1.3, 2]) {
    testWidgets('a past year dock keeps every button whole on a 320 dp phone '
        'at text scale $textScale', (WidgetTester tester) async {
      const Size phone = Size(320, 690);
      await _pumpPastYear(tester, size: phone, textScale: textScale);

      expect(tester.takeException(), isNull);
      final Rect dock = tester.getRect(find.byKey(meadowDockKey));
      final Map<String, Rect> buttons = _buttonRects(tester);
      for (final MapEntry<String, Rect> button in buttons.entries) {
        final Rect rect = button.value;
        expect(rect, _liesWithin(dock), reason: button.key);
        expect(rect, _liesWithin(Offset.zero & phone), reason: button.key);
        expect(rect.width, greaterThanOrEqualTo(48), reason: button.key);
        expect(rect.height, greaterThanOrEqualTo(48), reason: button.key);
      }
      expect(
        tester.getRect(
          find.descendant(
            of: find.byKey(meadowYearPickerButtonKey),
            matching: find.text('2025'),
          ),
        ),
        _liesWithin(buttons['year']!),
      );
      expect(
        tester
            .widget<Tooltip>(
              find.descendant(
                of: find.byKey(meadowReplayKey),
                matching: find.byType(Tooltip),
              ),
            )
            .message,
        meadowReplayLabel,
      );
      expect(find.bySemanticsLabel(meadowReplayLabel), findsOneWidget);
      for (final Key slider in const <Key>[
        meadowHourSliderKey,
        meadowGrowthSliderKey,
      ]) {
        expect(tester.getSize(find.byKey(slider)).width, greaterThan(48));
      }
    });
  }

  testWidgets('a past year dock on a 411 dp phone keeps its button places', (
    WidgetTester tester,
  ) async {
    await _pumpPastYear(tester, size: const Size(411, 890), textScale: 1);

    final Map<String, Rect> buttons = _buttonRects(tester);
    for (final MapEntry<String, Rect> expected in _roomyDockRects.entries) {
      expect(
        buttons[expected.key],
        _sameRectAs(expected.value),
        reason: expected.key,
      );
    }
  });
}
