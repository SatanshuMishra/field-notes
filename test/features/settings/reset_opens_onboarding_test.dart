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
import 'package:field_notes/data/sync/erase/local_journal_wipe.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/services/delete_all_service.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/chapters/opening_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/state/database_provider.dart';
import 'package:field_notes/state/media_provider.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../app/support/app_shell_harness.dart';

const Size _desktop = Size(1280, 800);
const int _pollLimit = 250;
const Duration _pollStep = Duration(milliseconds: 20);
const Duration _settleAfterUnmount = Duration(seconds: 5);

class _TemporaryPaths extends PathProviderPlatform {
  _TemporaryPaths(this.path);

  final String path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

class _FailingDeleteAll implements DeleteAllService {
  @override
  Future<DeleteAllResult> deleteAll() async =>
      throw const FileSystemException('disk gone');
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

Future<void> _pumpApp(WidgetTester tester, List<Override> overrides) async {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.macOS),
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
    await tester.pump();
  }
  expect(reached(), isTrue, reason: 'the condition never held');
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(_settleAfterUnmount);
}

Future<void> _onMac(WidgetTester tester, Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  try {
    await body();
    await _unmount(tester);
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<void> _resetFromTheDataPage(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('settings-button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(settingsTabKey(SettingsTab.data)));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(SettingsActionButton, 'Reset'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(confirmDialogConfirmKey));
  await tester.pump();
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets(
    'after Reset application the app opens on the first onboarding page',
    (WidgetTester tester) => _onMac(tester, () async {
      final _Device device = await _onboardedDeviceWithOneEntry(tester);
      await _pumpApp(tester, _overrides(device));
      expect(find.byType(OpeningChapter), findsNothing);

      await _resetFromTheDataPage(tester);
      await _until(
        tester,
        () => find.byType(OpeningChapter).evaluate().isNotEmpty,
      );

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
    }),
  );

  testWidgets(
    'a failed reset keeps the journal and says so',
    (WidgetTester tester) => _onMac(tester, () async {
      final _Device device = await _onboardedDeviceWithOneEntry(tester);
      await _pumpApp(
        tester,
        _overrides(
          device,
          extra: <Override>[
            localJournalWipeProvider.overrideWith(
              (Ref ref) async => LocalJournalWipe(
                database: device.database,
                keyStore: KeyStore(MemorySecureValues()),
                deleteAll: _FailingDeleteAll(),
              ),
            ),
          ],
        ),
      );

      await _resetFromTheDataPage(tester);
      const String failure = 'Reset failed. Your journal was not changed.';
      await _until(tester, () => find.text(failure).evaluate().isNotEmpty);

      expect(find.text(failure), findsOneWidget);
      expect(find.byType(OpeningChapter), findsNothing);
      expect(_gate(tester), OnboardingVisibility.hidden);
      expect(await tester.runAsync(device.entryCount), 1);
    }),
  );
}
