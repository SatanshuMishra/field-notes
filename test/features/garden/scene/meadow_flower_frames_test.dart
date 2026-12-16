import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/capture/core/capture_date.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/render/meadow_night_overlay.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../settings/support/fake_settings_repository.dart';
import '../support/garden_harness.dart';

const String _framesFolder = 'build/ship_1_14';
const int _meadowKey = 24601;
const int _buildFrames = 6000;
const Size _board = Size(1480, 1236);
const Duration _referenceOffset = Duration(hours: -6);

final DateTime _noon = DateTime.utc(2026, 9, 28, 18);
final DateTime _midnight = DateTime.utc(2026, 9, 29, 6);
final SkyLocation _edmonton = resolveSkyLocation(
  'America/Edmonton',
  _referenceOffset,
);

String _dateOf(int year, int index) =>
    captureDateKey(DateTime(year, 1, 1 + index));

List<int> _journaledIn(int through, int stride) => <int>[
  for (int index = 0; index < through; index++)
    if ((index * stride) % 10 < 7) index,
];

final List<int> _thisYear = _journaledIn(272, 7);
final List<int> _lastYear = _journaledIn(365, 3);

final List<Day> _days = <Day>[
  for (final int index in _thisYear)
    if (index % 13 != 5)
      dayOf(
        _dateOf(2026, index),
        mood: moodOrder[(index * 3 + index ~/ 11) % moodOrder.length],
      ),
  for (final int index in _lastYear)
    if (index % 17 != 3)
      dayOf(
        _dateOf(2025, index),
        mood: moodOrder[(index * 7 + index ~/ 29) % moodOrder.length],
      ),
];

final Map<String, int> _counts = <String, int>{
  for (final int index in _thisYear)
    _dateOf(2026, index): index % 5 == 0 ? 3 : 1,
  for (final int index in _lastYear)
    _dateOf(2025, index): index % 6 == 0 ? 3 : 1,
};

Future<void> _renderMeadow(
  WidgetTester tester, {
  required String name,
  required DateTime instant,
}) async {
  final GlobalKey boundary = GlobalKey();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _board;
  addTearDown(tester.view.reset);
  await tester.runAsync(loadMeadowNightOverlay);
  await tester.pumpWidget(
    ProviderScope(
      retry: (int retryCount, Object error) => null,
      overrides: <Override>[
        appSettingsProvider.overrideWith(
          (Ref ref) => Stream<AppSettings>.value(AppSettings.defaults),
        ),
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(_days),
        ),
        journalEntryCountsProvider.overrideWith(
          (Ref ref) => Stream<Map<String, int>>.value(_counts),
        ),
        settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
        journalSettingChangesProvider.overrideWith(
          (Ref ref) =>
              Stream<Map<String, String>>.value(const <String, String>{}),
        ),
        meadowKeyProvider.overrideWith((Ref ref) async => _meadowKey),
        skyClockProvider.overrideWithValue(() => instant),
        skyLocationProvider.overrideWith((Ref ref) async => _edmonton),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(
          platform: TargetPlatform.macOS,
          brightness: Brightness.light,
        ),
        home: Builder(
          builder: (BuildContext context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: RepaintBoundary(
              key: boundary,
              child: const Scaffold(body: GardenScreen()),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  final MeadowStageState stage = tester.state<MeadowStageState>(
    find.byType(MeadowStage),
  );
  for (int i = 0; i < _buildFrames && !stage.debugIsReady; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(stage.debugIsReady, isTrue, reason: '$name never grew');
  for (int i = 0; i < _buildFrames && tester.binding.hasScheduledFrame; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  final RenderRepaintBoundary render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final File target = File('$_framesFolder/$name.png');
  await tester.runAsync(() async {
    final ui.Image image = await render.toImage();
    try {
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (bytes == null) {
        throw StateError('Could not encode $name as PNG');
      }
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
  expect(target.existsSync(), isTrue, reason: name);
}

void main() {
  testWidgets('renders the meadow by day', (WidgetTester tester) async {
    await _renderMeadow(tester, name: 'meadow-day', instant: _noon);
  });

  testWidgets('renders the meadow at night', (WidgetTester tester) async {
    await _renderMeadow(tester, name: 'meadow-night', instant: _midnight);
  });
}
