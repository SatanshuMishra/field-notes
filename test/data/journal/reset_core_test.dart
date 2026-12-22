import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/drafts/draft_paths.dart';
import 'package:field_notes/data/journal/application_reset.dart';
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/journal/journal_delete_all_service.dart';
import 'package:field_notes/data/media/filesystem_media_store.dart';
import 'package:field_notes/data/settings/drift_settings_repository.dart';
import 'package:field_notes/data/settings/journal_settings_store.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/data/sync/erase/local_journal_wipe.dart';
import 'package:field_notes/domain/models/models.dart' as domain;
import 'package:field_notes/domain/services/export_service.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/data/export_delivery.dart';
import 'package:field_notes/features/data/export_runner.dart';
import 'package:field_notes/features/settings/journal_data_controller.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../features/settings/support/recording_reminder_scheduler.dart';

class _UnusedExport implements ExportService, ExportDelivery {
  @override
  Future<ExportBundle> buildBundle() async => fail('A reset never exports');

  @override
  Future<ExportOutcome> deliver({
    required List<int> zipBytes,
    required String fileName,
  }) async => fail('A reset never exports');
}

final class _RefusingSecureValues implements SecureValues {
  final MemorySecureValues _inner = MemorySecureValues();

  @override
  Future<String?> read(String key) => _inner.read(key);

  @override
  Future<void> write(String key, String value) => _inner.write(key, value);

  @override
  Future<void> delete(String key) async =>
      throw const FileSystemException('the key store refused');
}

final class _Device {
  _Device({
    required this.database,
    required this.home,
    required this.journal,
    required this.store,
  });

  final AppDatabase database;
  final Directory home;
  final DriftJournalRepository journal;
  final FilesystemMediaStore store;

  Directory get mediaRoot => Directory(p.join(home.path, 'media'));

  Directory get drafts => Directory(p.join(home.path, draftsSubdir));

  DriftSettingsRepository get settings => DriftSettingsRepository(
    database,
    JournalSettingsStore(database, ChangeRecorder(database)),
  );

  SettingsDataController resetter({
    SecureValues? secureValues,
    UploadCanceller? cancelUploads,
  }) {
    final LocalJournalWipe wipe = LocalJournalWipe(
      database: database,
      keyStore: KeyStore(secureValues ?? MemorySecureValues()),
      deleteAll: JournalDeleteAllService(
        database: database,
        mediaRoot: mediaRoot,
        draftsRoot: drafts,
      ),
      cancelUploads: cancelUploads,
    );
    final _UnusedExport export = _UnusedExport();
    Future<void> neverSynced({required bool startAgain}) async =>
        fail('sync is off');
    return JournalDataController(
      exportRunner: ExportRunner(exportService: export, delivery: export),
      reclaim: () async => fail('A reset never frees up space'),
      applicationReset: ApplicationReset(
        reminders: RecordingReminderScheduler(),
      ),
      syncOn: false,
      wipeLocally: ({required bool startAgain}) =>
          wipe.wipe(startAgain: startAgain),
      removeThisDevice: neverSynced,
      eraseEverywhere: neverSynced,
    );
  }

  Future<Map<String, String>> storedSettings() async => <String, String>{
    for (final Setting row in await database.select(database.settings).get())
      row.key: row.value,
  };

  Future<void> expectStartsAgain() async {
    expect(await database.select(database.entries).get(), isEmpty);
    expect(await database.select(database.days).get(), isEmpty);
    expect(
      (await storedSettings())['onboarding_status'],
      OnboardingStatus.pending.id,
    );
  }
}

Future<_Device> _onboardedDeviceWithOneEntry() async {
  final AppDatabase database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final Directory home = await Directory.systemTemp.createTemp('fn_reset_core');
  addTearDown(() => home.delete(recursive: true));
  final ChangeRecorder recorder = ChangeRecorder(database);
  final DriftJournalRepository journal = DriftJournalRepository(
    database,
    recorder: recorder,
  );
  final _Device device = _Device(
    database: database,
    home: home,
    journal: journal,
    store: FilesystemMediaStore(
      database: database,
      recorder: recorder,
      root: Directory(p.join(home.path, 'media')),
    ),
  );
  await device.settings.setOnboardingStatus(OnboardingStatus.done);
  await device.settings.setNotificationPermissionAsked(true);
  final domain.Day day = await journal.ensureDayForDate('2026-12-20');
  await journal.createEntry(
    dayId: day.id,
    type: domain.EntryType.text,
    textContent: 'A line before the reset.',
  );
  return device;
}

Future<domain.MediaBlob> _photoEntry(_Device device) async {
  final domain.MediaBlob photo = await device.store.putBytes(
    bytes: List<int>.generate(300, (int index) => index % 251),
    mime: 'image/jpeg',
    kind: domain.MediaKind.photo,
  );
  final domain.Day day = await device.journal.ensureDayForDate('2026-12-20');
  final domain.Entry entry = await device.journal.createEntry(
    dayId: day.id,
    type: domain.EntryType.text,
    textContent: 'A photo of the river.',
  );
  await device.journal.addPhoto(
    entryId: entry.id,
    mediaId: photo.id,
    sortOrder: 0,
  );
  return photo;
}

Future<void> _makeReadOnly(Directory folder) async {
  await Process.run('chmod', <String>['555', folder.path]);
  addTearDown(() => Process.run('chmod', <String>['755', folder.path]));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('a reset records that the welcome pages are due', () async {
    final _Device device = await _onboardedDeviceWithOneEntry();

    final DataActionResult result = await device.resetter().resetApplication(
      ResetChoice.thisDevice,
    );
    await device.settings.setNotificationPermissionAsked(true);

    expect(result, isA<DataActionSucceeded>());
    await device.expectStartsAgain();
    expect(
      (await device.settings.load()).onboardingStatus,
      OnboardingStatus.pending,
    );
  });

  test(
    'a reset that cannot finish its database step changes nothing',
    () async {
      final _Device device = await _onboardedDeviceWithOneEntry();
      await _photoEntry(device);
      final Map<String, String> settingsBefore = await device.storedSettings();
      final int photosBefore =
          (await device.database.select(device.database.entryPhotos).get())
              .length;
      await device.database.customStatement(
        'CREATE TRIGGER refuse_settings_delete BEFORE DELETE ON settings '
        "BEGIN SELECT RAISE(ABORT, 'refused'); END",
      );

      final DataActionResult result = await device.resetter().resetApplication(
        ResetChoice.thisDevice,
      );

      expect(result, isA<DataActionFailed>());
      expect(
        await device.database.select(device.database.entries).get(),
        hasLength(2),
      );
      expect(
        await device.database.select(device.database.entryPhotos).get(),
        hasLength(photosBefore),
      );
      expect(await device.storedSettings(), settingsBefore);
    },
  );

  test('a file that cannot be deleted does not stop the reset', () async {
    final _Device device = await _onboardedDeviceWithOneEntry();
    final domain.MediaBlob photo = await _photoEntry(device);
    final File stuck = File(device.store.absolutePath(photo));
    await _makeReadOnly(stuck.parent);

    final DataActionResult result = await device.resetter().resetApplication(
      ResetChoice.thisDevice,
    );

    expect(result, isA<DataActionSucceeded>());
    await device.expectStartsAgain();
    expect(await stuck.exists(), isTrue);
    expect((await device.storedSettings())[resetLeftoversKey], isNotNull);
  });

  test('a key store that refuses to clear does not stop the reset', () async {
    final _Device device = await _onboardedDeviceWithOneEntry();

    final DataActionResult result = await device
        .resetter(secureValues: _RefusingSecureValues())
        .resetApplication(ResetChoice.thisDevice);

    expect(result, isA<DataActionSucceeded>());
    await device.expectStartsAgain();
    expect((await device.storedSettings())[resetLeftoversKey], isNotNull);
  });

  test('uploads that cannot be cancelled do not stop the reset', () async {
    final _Device device = await _onboardedDeviceWithOneEntry();
    int cancelAttempts = 0;

    final DataActionResult result = await device
        .resetter(
          cancelUploads: () async {
            cancelAttempts++;
            throw const SocketException('the upload service is gone');
          },
        )
        .resetApplication(ResetChoice.thisDevice);

    expect(result, isA<DataActionSucceeded>());
    expect(cancelAttempts, 2);
    await device.expectStartsAgain();
  });
}
