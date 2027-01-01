import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_tabs.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_phone_page.dart';
import 'package:field_notes/features/garden/widgets/meadow_study_controls.dart';
import 'package:field_notes/features/garden/widgets/meadow_year_picker.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/rendering.dart';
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

typedef _Phone = ({double width, double height, double textScale});

const List<_Phone> _dockPhones = <_Phone>[
  (width: 360, height: 740, textScale: 1),
  (width: 360, height: 740, textScale: 1.3),
  (width: 384, height: 800, textScale: 1),
  (width: 384, height: 800, textScale: 1.15),
  (width: 393, height: 850, textScale: 1.15),
  (width: 412, height: 900, textScale: 1),
  (width: 412, height: 900, textScale: 1.3),
];

const List<_Phone> _roomyPhones = <_Phone>[
  (width: 412, height: 900, textScale: 1),
  (width: 740, height: 360, textScale: 1),
  (width: 915, height: 412, textScale: 1.3),
];

const List<_Phone> _studyPhones = <_Phone>[
  (width: 360, height: 740, textScale: 1.8),
  (width: 360, height: 740, textScale: 2),
  (width: 384, height: 800, textScale: 2),
  (width: 393, height: 850, textScale: 2),
  (width: 412, height: 900, textScale: 2),
];

String _nameOf(_Phone phone) =>
    '${phone.width.toInt()} dp, text x${phone.textScale}';

Future<void> _pumpPhone(WidgetTester tester, _Phone phone) async {
  tester.view.physicalSize = Size(phone.width, phone.height);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = phone.textScale;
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
}

Future<void> _tapAndSettle(WidgetTester tester, Finder target) async {
  await tester.tap(target, warnIfMissed: false);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _pickTime(WidgetTester tester, String label) async {
  await _tapAndSettle(tester, find.byKey(meadowTimeButtonKey));
  await _tapAndSettle(
    tester,
    find
        .descendant(
          of: find.byKey(meadowPopoverKey),
          matching: find.text(label),
        )
        .last,
  );
  if (find.byKey(meadowPopoverKey).evaluate().isNotEmpty) {
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
  expect(find.byKey(meadowPopoverKey), findsNothing);
}

RenderParagraph _timeLabel(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byKey(meadowTimeButtonKey),
        matching: find.byType(RichText),
      ),
    );

Rect _rectOf(WidgetTester tester, Key key) => tester.getRect(find.byKey(key));

Rect? _hintPill(WidgetTester tester) {
  final Finder hint = find.text(meadowStageHint);
  if (hint.evaluate().isEmpty) {
    return null;
  }
  return tester.getRect(
    find.ancestor(of: hint, matching: find.byType(DecoratedBox)).first,
  );
}

void main() {
  testWidgets(
    'the phone dock keeps every time label whole and raises the season '
    'button above the dock when the dock has no room for it',
    (WidgetTester tester) async {
      for (final _Phone phone in _dockPhones) {
        final String name = _nameOf(phone);
        await _pumpPhone(tester, phone);
        for (final String label in <String>['Afternoon', 'Now']) {
          await _pickTime(tester, label);
          final RenderParagraph text = _timeLabel(tester);
          expect(
            text.text.toPlainText(),
            label,
            reason: '$name, $label picked',
          );
          expect(
            text.didExceedMaxLines,
            isFalse,
            reason: '$name: "$label" is cut to ${text.size.width} px',
          );
        }
        final Rect dock = _rectOf(tester, meadowDockKey);
        final Rect time = _rectOf(tester, meadowTimeButtonKey);
        final Rect season = _rectOf(tester, meadowSeasonButtonKey);
        final Rect view = Offset.zero & tester.view.physicalSize;
        expect(season.size, const Size(48, 48), reason: name);
        expect(view.contains(season.topLeft), isTrue, reason: name);
        expect(view.contains(season.bottomRight), isTrue, reason: name);
        final bool inDock = find
            .descendant(
              of: find.byKey(meadowDockKey),
              matching: find.byKey(meadowSeasonButtonKey),
            )
            .evaluate()
            .isNotEmpty;
        if (inDock) {
          expect(season.left, closeTo(time.right + 8, 0.01), reason: name);
          expect(season.bottom, dock.bottom, reason: name);
        } else {
          expect(season.right, view.width - 12, reason: name);
          expect(season.bottom, dock.top - 12, reason: name);
          final Rect? hint = _hintPill(tester);
          if (hint != null) {
            expect(
              hint.bottom,
              lessThanOrEqualTo(season.top - 8),
              reason: '$name: the stage hint sits under the season button',
            );
          }
        }
        for (final Key key in <Key>[
          meadowYearPickerButtonKey,
          meadowTimeButtonKey,
          meadowDetailsButtonKey,
          meadowFullScreenButtonKey,
        ]) {
          final Rect button = _rectOf(tester, key);
          expect(
            dock.inflate(0.5).contains(button.topLeft) &&
                dock.inflate(0.5).contains(button.bottomRight),
            isTrue,
            reason: '$name: $key at $button lies outside the dock $dock',
          );
          expect(
            button.overlaps(season),
            isFalse,
            reason: '$name: $key overlaps the season button',
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets(
    'the phone dock names the season beside the time pill wherever the time '
    'pill keeps its widest label',
    (WidgetTester tester) async {
      for (final _Phone roomy in _roomyPhones) {
        await _pumpPhone(tester, roomy);
        expect(
          find.descendant(
            of: find.byKey(meadowDockKey),
            matching: find.byKey(meadowSeasonButtonKey),
          ),
          findsOneWidget,
          reason: _nameOf(roomy),
        );
        expect(
          _rectOf(tester, meadowSeasonButtonKey).left,
          closeTo(_rectOf(tester, meadowTimeButtonKey).right + 8, 0.01),
          reason: _nameOf(roomy),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }

      const _Phone tight = (width: 384, height: 800, textScale: 1);
      await _pumpPhone(tester, tight);
      expect(
        find.descendant(
          of: find.byKey(meadowDockKey),
          matching: find.byKey(meadowSeasonButtonKey),
        ),
        findsNothing,
      );
      expect(find.byKey(meadowSeasonButtonKey), findsOneWidget);
      expect(
        tester.widget<MeadowStage>(find.byType(MeadowStage)).overlayBottom,
        tester.view.physicalSize.height -
            _rectOf(tester, meadowDockKey).top +
            12 +
            meadowPhoneSeasonRise,
      );
    },
  );

  testWidgets(
    'the past-year phone panel keeps its full width, so its rows fit with '
    'large text, and the season button sits above it',
    (WidgetTester tester) async {
      for (final _Phone phone in _studyPhones) {
        final String name = _nameOf(phone);
        await _pumpPhone(tester, phone);
        await _tapAndSettle(tester, find.byKey(meadowYearPickerButtonKey));
        await _tapAndSettle(tester, find.text('2025').last);
        expect(find.byKey(meadowStudyPanelKey), findsOneWidget, reason: name);

        final Rect panel = _rectOf(tester, meadowStudyPanelKey);
        final Rect season = _rectOf(tester, meadowSeasonButtonKey);
        expect(panel.left, 12, reason: name);
        expect(panel.right, phone.width - 12, reason: name);
        expect(season.size, const Size(48, 48), reason: name);
        expect(season.right, phone.width - 12, reason: name);
        expect(season.bottom, panel.top - 8, reason: name);
        expect(
          season.top,
          greaterThan(_rectOf(tester, meadowTitleBlockKey).bottom),
          reason: '$name: the season button reaches the title',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets(
    'a raised season button leaves while the details sheet is open and '
    'comes back when it closes',
    (WidgetTester tester) async {
      const _Phone tight = (width: 384, height: 800, textScale: 1);
      await _pumpPhone(tester, tight);
      expect(find.byKey(meadowSeasonButtonKey), findsOneWidget);
      await _tapAndSettle(tester, find.byKey(meadowDetailsButtonKey));
      expect(find.byKey(meadowSeasonButtonKey), findsNothing);
      await _tapAndSettle(tester, find.byKey(meadowDetailsCloseKey));
      expect(find.byKey(meadowSeasonButtonKey), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());

      await _pumpPhone(tester, tight);
      await _tapAndSettle(tester, find.byKey(meadowYearPickerButtonKey));
      await _tapAndSettle(tester, find.text('2025').last);
      final Rect panel = _rectOf(tester, meadowStudyPanelKey);
      expect(_rectOf(tester, meadowSeasonButtonKey).bottom, panel.top - 8);
      await _tapAndSettle(tester, find.byKey(meadowDetailsButtonKey));
      expect(find.byKey(meadowSeasonButtonKey), findsNothing);
      expect(_rectOf(tester, meadowStudyPanelKey), panel);
      await _tapAndSettle(tester, find.byKey(meadowDetailsCloseKey));
      expect(_rectOf(tester, meadowSeasonButtonKey).bottom, panel.top - 8);
    },
  );
}
