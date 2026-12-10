import 'dart:async';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/features/garden/model/meadow_land.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_picker_page.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../settings/support/fake_settings_repository.dart';

const Size _phone = Size(384, 832);
const int _meadowKey = 24601;
const String _open = 'open picker';

final SkyLocation _location = resolveSkyLocation(null, Duration.zero);

class _Opened {
  int? popped;
  bool closed = false;
}

Future<_Opened> _openPicker(
  WidgetTester tester, {
  required DateTime now,
  required FakeSettingsRepository settings,
  int year = 2027,
}) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _Opened opened = _Opened();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        skyClockProvider.overrideWithValue(() => now),
        skyLocationProvider.overrideWith((Ref ref) async => _location),
        journalSettingChangesProvider.overrideWith(
          (Ref ref) =>
              Stream<Map<String, String>>.value(const <String, String>{}),
        ),
      ],
      child: MaterialApp(
        theme: fieldNotesTheme(platform: TargetPlatform.android),
        home: Builder(
          builder: (BuildContext context) => Center(
            child: TextButton(
              onPressed: () async {
                opened.popped = await Navigator.of(context)
                    .push<int?>(meadowPickerRoute(year));
                opened.closed = true;
              },
              child: const Text(_open),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text(_open));
  await _settle(tester);
  expect(find.byType(MeadowPickerPage), findsOneWidget);
  return opened;
}

class _SlowKeep extends FakeSettingsRepository {
  final Completer<void> written = Completer<void>();

  @override
  Future<void> setYearLand(int year, int seed) async {
    await written.future;
    await super.setYearLand(year, seed);
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 6; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _onPhone(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

int _sceneSeed(WidgetTester tester) =>
    tester.widget<MeadowStage>(find.byType(MeadowStage)).seed;

Finder _named(String label) => find.bySemanticsLabel(label);

void main() {
  testWidgets('the 2027 picker asks where the flowers of 2027 grow', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      await _openPicker(
        tester,
        now: DateTime(2026, 12, 26, 10),
        settings: FakeSettingsRepository(),
      );
      expect(find.text('your 2027 meadow'), findsOneWidget);
      expect(find.text("Pick where 2027's flowers grow."), findsOneWidget);
      expect(
        find.textContaining('Pick your meadow for 2027.', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(meadowPickerKeepKey),
          matching: find.text('Keep for 2027'),
        ),
        findsOneWidget,
      );
      expect(_named('Back'), findsOneWidget);
      expect(
        tester.getSemantics(_named('Back')),
        isSemantics(label: 'Back', isButton: true, isEnabled: true),
      );
      await _close(tester);
    });
    semantics.dispose();
  });

  testWidgets('Keep for 2027 stores the shown land and returns it', (
    WidgetTester tester,
  ) async {
    await _onPhone(() async {
      final FakeSettingsRepository settings = FakeSettingsRepository();
      final int land = meadowSeed(_meadowKey, 2027);
      final int next = candidateLand(start: land, index: 1);
      final _Opened opened = await _openPicker(
        tester,
        now: DateTime(2026, 12, 26, 10),
        settings: settings,
      );
      expect(_sceneSeed(tester), land);
      await tester.tap(find.byTooltip('Next meadow'));
      await _settle(tester);
      expect(_sceneSeed(tester), next);
      await tester.tap(find.byKey(meadowPickerKeepKey));
      await _settle(tester);
      expect(await settings.yearLands(), <int, int>{2027: next});
      expect(opened.closed, isTrue);
      expect(opened.popped, next);
      expect(find.byType(MeadowPickerPage), findsNothing);
      await _close(tester);
    });
  });

  testWidgets('Back while the land is being kept waits for it and returns it', (
    WidgetTester tester,
  ) async {
    await _onPhone(() async {
      final _SlowKeep settings = _SlowKeep();
      final int next = candidateLand(
        start: meadowSeed(_meadowKey, 2027),
        index: 1,
      );
      final _Opened opened = await _openPicker(
        tester,
        now: DateTime(2026, 12, 26, 10),
        settings: settings,
      );
      await tester.tap(find.byTooltip('Next meadow'));
      await _settle(tester);
      await tester.tap(find.byKey(meadowPickerKeepKey));
      await tester.pump();

      await tester.tap(find.byKey(meadowPickerBackKey));
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(opened.closed, isFalse);
      expect(find.byType(MeadowPickerPage), findsOneWidget);

      settings.written.complete();
      await _settle(tester);

      expect(tester.takeException(), isNull);
      expect(await settings.yearLands(), <int, int>{2027: next});
      expect(opened.closed, isTrue);
      expect(opened.popped, next);
      await _close(tester);
    });
  });

  testWidgets('a kept meadow reopens on its land with nothing to keep', (
    WidgetTester tester,
  ) async {
    await _onPhone(() async {
      await _openPicker(
        tester,
        now: DateTime(2026, 12, 28, 12),
        settings: FakeSettingsRepository(
          yearLands: const <int, int>{2027: 4242},
        ),
      );
      expect(_sceneSeed(tester), 4242);
      expect(
        find.text('Change it any time until December 31.'),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(meadowPickerWaitingKey),
          matching: find.text('Kept for 2027'),
        ),
        findsOneWidget,
      );
      expect(find.text('Keep for 2027'), findsNothing);
      await tester.tap(find.byTooltip('Next meadow'));
      await _settle(tester);
      expect(find.text('Keep for 2027'), findsOneWidget);
      expect(find.text('Kept for 2027'), findsNothing);
      await _close(tester);
    });
  });

  testWidgets('after 11 pm the picker only shows the kept land', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      await _openPicker(
        tester,
        now: DateTime(2026, 12, 31, 23, 30),
        settings: FakeSettingsRepository(
          yearLands: const <int, int>{2027: 4242},
        ),
      );
      expect(_sceneSeed(tester), 4242);
      expect(find.text('It opens at midnight.'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(meadowPickerWaitingKey),
          matching: find.text('Opens at midnight'),
        ),
        findsOneWidget,
      );
      expect(find.text('Keep for 2027'), findsNothing);
      for (final String control in <String>[
        'Previous meadow',
        'A random meadow',
        'Next meadow',
      ]) {
        expect(_named(control), findsNothing, reason: control);
      }
      await _close(tester);
    });
    semantics.dispose();
  });

  testWidgets(
    'a picker for the current year asks for this year whatever next year '
    'holds',
    (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await _onPhone(() async {
        await _openPicker(
          tester,
          now: DateTime(2027, 12, 31, 23, 30),
          settings: FakeSettingsRepository(
            yearLands: const <int, int>{2028: 5},
          ),
        );
        expect(_sceneSeed(tester), meadowSeed(_meadowKey, 2027));
        expect(find.text("Pick where 2027's flowers grow."), findsOneWidget);
        expect(find.text('Keep for 2027'), findsOneWidget);
        for (final String control in <String>[
          'Previous meadow',
          'A random meadow',
          'Next meadow',
        ]) {
          expect(_named(control), findsOneWidget, reason: control);
        }
        await _close(tester);
      });
      semantics.dispose();
    },
  );
}
