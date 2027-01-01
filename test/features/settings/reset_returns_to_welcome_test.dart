import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart' show AppDatabase;
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/settings/drift_settings_repository.dart';
import 'package:field_notes/data/settings/journal_settings_store.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/chapters/opening_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/settings/widgets/delete_all_dialog.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/state/database_provider.dart';
import 'package:field_notes/state/media_provider.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../app/support/app_shell_harness.dart';

const Size _desktop = Size(1280, 800);
const Size _phone = Size(411, 869);
const int _pollLimit = 250;
const Duration _frameStep = Duration(milliseconds: 50);
const Duration _pollStep = Duration(milliseconds: 20);
const Duration _settleAfterUnmount = Duration(seconds: 5);

class _TemporaryPaths extends PathProviderPlatform {
  _TemporaryPaths(this.path);

  final String path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

final class _Device {
  _Device(this.database, this.home);

  final AppDatabase database;
  final Directory home;

  Future<int> entryCount() async =>
      (await database.select(database.entries).get()).length;
}

Future<_Device> _onboardedDeviceWithOneEntry(WidgetTester tester) async {
  final AppDatabase database = AppDatabase(NativeDatabase.memory());
  addTearDown(() => tester.runAsync(database.close));
  final Directory home = (await tester.runAsync(
    () => Directory.systemTemp.createTemp('fn_reset_onboarding'),
  ))!;
  addTearDown(() => tester.runAsync(() => home.delete(recursive: true)));
  final PathProviderPlatform previous = PathProviderPlatform.instance;
  PathProviderPlatform.instance = _TemporaryPaths(p.join(home.path, 'tmp'));
  addTearDown(() => PathProviderPlatform.instance = previous);
  await tester.runAsync(() async {
    await Directory(p.join(home.path, 'tmp')).create(recursive: true);
    final ChangeRecorder recorder = ChangeRecorder(database);
    await DriftSettingsRepository(
      database,
      JournalSettingsStore(database, recorder),
    ).setOnboardingStatus(OnboardingStatus.done);
    await DriftSettingsRepository(
      database,
      JournalSettingsStore(database, recorder),
    ).setNotificationPermissionAsked(true);
    final DriftJournalRepository journal = DriftJournalRepository(
      database,
      recorder: recorder,
    );
    final Day day = await journal.ensureDayForDate('2026-06-10');
    await journal.createEntry(
      dayId: day.id,
      type: EntryType.text,
      textContent: 'A line before the reset.',
    );
  });
  return _Device(database, home);
}

List<Override> _overrides(_Device device, {List<Override> extra = const []}) {
  final Set<Object> real = <Object>{
    journalRepositoryProvider,
    settingsRepositoryProvider,
  };
  return <Override>[
    for (final Override override in shellOverrides())
      if (!real.contains(override.origin)) override,
    databaseProvider.overrideWithValue(device.database),
    mediaRootProvider.overrideWith(
      (Ref ref) async => Directory(p.join(device.home.path, 'media')),
    ),
    mediaDraftsRootProvider.overrideWith(
      (Ref ref) async => Directory(p.join(device.home.path, 'drafts')),
    ),
    keyStoreProvider.overrideWithValue(KeyStore(MemorySecureValues())),
    skyClockProvider.overrideWithValue(() => DateTime(2026, 6, 10, 12)),
    onboardingCountryCodeProvider.overrideWithValue('US'),
    ...extra,
  ];
}

Future<void> _pumpApp(
  WidgetTester tester,
  List<Override> overrides,
  TargetPlatform platform,
) async {
  tester.view.physicalSize = platform == TargetPlatform.android
      ? _phone
      : _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: const OnboardingHost(child: AppShell()),
      ),
    ),
  );
  await _until(tester, () => _gate(tester) == OnboardingVisibility.hidden);
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(AppShell)));

OnboardingVisibility? _gate(WidgetTester tester) =>
    _container(tester).read(onboardingGateProvider).value;

Future<void> _until(WidgetTester tester, bool Function() reached) async {
  for (int poll = 0; poll < _pollLimit && !reached(); poll++) {
    await tester.runAsync(() => Future<void>.delayed(_pollStep));
    await tester.pump(_frameStep);
  }
  expect(reached(), isTrue, reason: 'the condition never held');
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(_settleAfterUnmount);
}

Future<void> _onPlatform(
  WidgetTester tester,
  TargetPlatform platform,
  Future<void> Function() body,
) async {
  debugDefaultTargetPlatformOverride = platform;
  try {
    await body();
    await _unmount(tester);
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<void> _resetFromTheDataPage(
  WidgetTester tester,
  TargetPlatform platform,
) async {
  await tester.tap(
    find.byKey(
      ValueKey<String>(
        platform == TargetPlatform.android ? 'gear-button' : 'settings-button',
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(settingsTabKey(SettingsTab.data)));
  await tester.pumpAndSettle();
  final Finder reset = find.widgetWithText(SettingsActionButton, 'Reset');
  await tester.scrollUntilVisible(
    reset,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(reset);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(
      of: find.byKey(resetWordFieldKey),
      matching: find.byType(EditableText),
    ),
    'delete',
  );
  await tester.pump();
  await tester.tap(find.byKey(resetConfirmKey));
  await tester.pump();
}

Future<void> _expectFirstWelcomePage(
  WidgetTester tester,
  _Device device,
) async {
  await _until(tester, () => find.byType(OpeningChapter).evaluate().isNotEmpty);
  expect(find.byType(OpeningChapter), findsOneWidget);
  expect(_gate(tester), OnboardingVisibility.shown);
  expect(
    _container(tester).read(onboardingControllerProvider),
    isA<OnboardingFlowRunning>().having(
      (OnboardingFlowRunning flow) => flow.chapter,
      'chapter',
      OnboardingChapter.opening,
    ),
  );
  expect(await tester.runAsync(device.entryCount), 0);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('one confirmed reset shows the first welcome page', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.windows,
      TargetPlatform.macOS,
    ]) {
      await _onPlatform(tester, platform, () async {
        final _Device device = await _onboardedDeviceWithOneEntry(tester);
        await _pumpApp(tester, _overrides(device), platform);
        expect(find.byType(OpeningChapter), findsNothing);

        await _resetFromTheDataPage(tester, platform);

        await _expectFirstWelcomePage(tester, device);
      });
    }
  });

  testWidgets('a stuck file still leads to the first welcome page', (
    WidgetTester tester,
  ) async {
    await _onPlatform(tester, TargetPlatform.macOS, () async {
      final _Device device = await _onboardedDeviceWithOneEntry(tester);
      final Directory held = Directory(
        p.join(device.home.path, 'media', 'blobs', 'ab'),
      );
      await tester.runAsync(() async {
        await held.create(recursive: true);
        await File(p.join(held.path, '${'c' * 62}.m4a')).writeAsString('x');
        await Process.run('chmod', <String>['555', held.path]);
      });
      addTearDown(() => Process.runSync('chmod', <String>['755', held.path]));
      await _pumpApp(tester, _overrides(device), TargetPlatform.macOS);

      await _resetFromTheDataPage(tester, TargetPlatform.macOS);

      await _expectFirstWelcomePage(tester, device);
    });
  });
}
