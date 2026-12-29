import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_desktop_page.dart';
import 'package:field_notes/features/garden/widgets/meadow_details_panel.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_year_picker.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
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

typedef _Layout = ({double page, bool details, double textScale});

const List<_Layout> _layouts = <_Layout>[
  (page: 652, details: false, textScale: 1),
  (page: 684, details: false, textScale: 1),
  (page: 760, details: true, textScale: 1),
  (page: 800, details: true, textScale: 1),
  (page: 860, details: true, textScale: 1),
  (page: 896, details: true, textScale: 1),
  (page: 1280, details: true, textScale: 1),
  (page: 1280, details: true, textScale: 1.3),
  (page: 1280, details: false, textScale: 1),
];

Future<List<String>> _pumpPage(WidgetTester tester, _Layout layout) async {
  tester.view.physicalSize = Size(layout.page, 760);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = layout.textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final FakeSettingsRepository settings = FakeSettingsRepository();
  final List<String> problems = <String>[];
  final FlutterExceptionHandler? report = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) =>
      problems.add(details.exceptionAsString().split('\n').first);
  try {
    await tester.pumpWidget(
      gardenHarness(
        const GardenScreen(),
        platform: TargetPlatform.macOS,
        settings: settings.watch(),
        overrides: <Override>[
          settingsRepositoryProvider.overrideWithValue(settings),
          journalSettingChangesProvider.overrideWith(
            (Ref ref) =>
                Stream<Map<String, String>>.value(const <String, String>{}),
          ),
          allDaysProvider.overrideWith(
            (Ref ref) => Stream<List<Day>>.value(<Day>[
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
    if (layout.details) {
      await tester.tap(find.byKey(meadowDetailsButtonKey));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
  } finally {
    FlutterError.onError = report;
  }
  return problems;
}

void _expectInside(WidgetTester tester, Key key, Rect dock, String layout) {
  final Rect button = tester.getRect(find.byKey(key));
  expect(
    dock.inflate(0.5).contains(button.topLeft) &&
        dock.inflate(0.5).contains(button.bottomRight),
    isTrue,
    reason: '$layout: $key at $button lies outside the dock $dock',
  );
}

void main() {
  testWidgets(
    'the desktop dock keeps every button inside it at the narrowest pages',
    (WidgetTester tester) async {
      for (final _Layout layout in _layouts) {
        final String name =
            '${layout.page} px, details ${layout.details ? 'open' : 'closed'}, '
            'text x${layout.textScale}';
        final List<String> problems = await _pumpPage(tester, layout);
        expect(problems, isEmpty, reason: name);
        final Rect dock = tester.getRect(find.byKey(meadowDockKey));
        final double room =
            layout.page - (layout.details ? meadowDetailsPanelReserve : 0);
        expect(dock.right, lessThanOrEqualTo(room + 0.5), reason: name);
        for (final Key key in <Key>[
          meadowYearPickerButtonKey,
          meadowDetailsButtonKey,
          meadowFullScreenButtonKey,
        ]) {
          _expectInside(tester, key, dock, name);
        }
        if (layout.page >= 800) {
          expect(
            find.byKey(meadowSeasonButtonKey),
            findsOneWidget,
            reason: name,
          );
          _expectInside(tester, meadowSeasonButtonKey, dock, name);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets('a wide dock names the season pick and a tight one shows the '
      'leaf', (WidgetTester tester) async {
    await _pumpPage(tester, (page: 1280, details: false, textScale: 1));
    expect(
      find.descendant(
        of: find.byKey(meadowSeasonButtonKey),
        matching: find.text(meadowSeasonChoiceLabel(SeasonPick.followsYear)),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());

    await _pumpPage(tester, (page: 860, details: true, textScale: 1));
    expect(
      find.descendant(
        of: find.byKey(meadowSeasonButtonKey),
        matching: find.text(meadowSeasonChoiceLabel(SeasonPick.followsYear)),
      ),
      findsNothing,
    );
    expect(
      tester.getSemantics(find.byKey(meadowSeasonButtonKey)),
      isSemantics(
        label: meadowSeasonControlLabel(SeasonPick.followsYear),
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.byKey(meadowSeasonButtonKey));
    await tester.pump();
    expect(find.byKey(meadowDropUpKey), findsOneWidget);
  });

  testWidgets('the season menu closes when narrowing the window drops its '
      'control, so the next click reaches the dock', (
    WidgetTester tester,
  ) async {
    await _pumpPage(tester, (page: 860, details: true, textScale: 1));
    await tester.tap(find.byKey(meadowSeasonButtonKey));
    await tester.pump();
    expect(find.byKey(meadowDropUpKey), findsOneWidget);

    tester.view.physicalSize = const Size(760, 760);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(meadowSeasonButtonKey), findsNothing);
    expect(find.byKey(meadowDropUpKey), findsNothing);
    expect(find.byKey(meadowDropUpBarrierKey), findsNothing);

    bool detailsOpen() =>
        tester.widget<MeadowDetailsPanel>(find.byType(MeadowDetailsPanel)).open;
    expect(detailsOpen(), isTrue);
    await tester.tap(find.byKey(meadowDetailsButtonKey));
    await tester.pump();
    expect(detailsOpen(), isFalse);
  });
}
