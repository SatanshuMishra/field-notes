import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/drafts/draft_paths.dart';
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/journal/journal_delete_all_service.dart';
import 'package:field_notes/data/journal/reset_leftover_sweep.dart';
import 'package:field_notes/data/media/blob_paths.dart';
import 'package:field_notes/data/media/filesystem_media_store.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/data/sync/erase/local_journal_wipe.dart';
import 'package:field_notes/domain/models/models.dart' as domain;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const String _unknownBlobId =
    'ab0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcd';

final class _Device {
  _Device({required this.database, required this.home, required this.values})
    : resetAt = DateTime.now().toUtc().subtract(const Duration(minutes: 1));

  final DateTime resetAt;
  final AppDatabase database;
  final Directory home;
  final MemorySecureValues values;

  Directory get mediaRoot => Directory(p.join(home.path, 'media'));

  Directory get drafts => Directory(p.join(home.path, draftsSubdir));

  Directory get temporary => Directory(p.join(home.path, 'tmp'));

  ChangeRecorder get recorder => ChangeRecorder(database);

  FilesystemMediaStore get store => FilesystemMediaStore(
    database: database,
    recorder: recorder,
    root: mediaRoot,
    drafts: drafts,
  );

  ResetLeftoverSweep sweep() => ResetLeftoverSweep(
    database: database,
    keyStore: KeyStore(values),
    mediaRoot: mediaRoot,
    draftsRoot: drafts,
    temporaryDirectory: () async => temporary,
  );

  Future<void> markReset() => database
      .into(database.settings)
      .insert(
        SettingsCompanion.insert(
          key: resetLeftoversKey,
          value: resetAt.toIso8601String(),
        ),
      );

  Future<String?> marker() async => (await (database.select(
    database.settings,
  )..where((t) => t.key.equals(resetLeftoversKey))).getSingleOrNull())?.value;

  Future<File> write(String relative, {DateTime? modified}) async {
    final File file = File(p.join(home.path, relative));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(const <int>[1, 2, 3]);
    await file.setLastModified(
      modified ?? resetAt.subtract(const Duration(hours: 1)),
    );
    return file;
  }

  Future<File> unknownMediaFile() =>
      write(p.join('media', '${relPathForId(_unknownBlobId)}.jpg'));
}

final class _KeysThatWillNotClear implements SecureValues {
  _KeysThatWillNotClear(this._inner);

  final MemorySecureValues _inner;

  @override
  Future<String?> read(String key) => _inner.read(key);

  @override
  Future<void> write(String key, String value) => _inner.write(key, value);

  @override
  Future<void> delete(String key) async =>
      throw const KeyAccessException('held by another program');
}

Future<_Device> _device() async {
  final AppDatabase database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final Directory home = await Directory.systemTemp.createTemp('fn_sweep');
  addTearDown(() => home.delete(recursive: true));
  return _Device(
    database: database,
    home: home,
    values: MemorySecureValues(<String, String>{
      KeyStore.deviceIdKey: 'device-in-use',
    }),
  );
}

Future<void> _makeReadOnly(Directory folder) async {
  await Process.run('chmod', <String>['555', folder.path]);
  addTearDown(() => Process.run('chmod', <String>['755', folder.path]));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('the next open deletes what the reset left behind', () async {
    final _Device device = await _device();
    await device.markReset();
    final File media = await device.unknownMediaFile();
    final File draft = await device.write(
      p.join(draftsSubdir, '01J0000000000000000000000A$draftExtension'),
    );
    final File temporary = await device.write(
      p.join('media', mediaTmpSubdir, 'upload.part'),
    );

    await device.sweep().sweep();

    expect(await media.exists(), isFalse);
    expect(await draft.exists(), isFalse);
    expect(await temporary.exists(), isFalse);
    expect(await device.marker(), isNull);
  });

  test('a file that is still stuck stays marked for the next open', () async {
    final _Device device = await _device();
    await device.markReset();
    final File media = await device.unknownMediaFile();
    await _makeReadOnly(media.parent);

    await device.sweep().sweep();

    expect(await media.exists(), isTrue);
    expect(await device.marker(), device.resetAt.toIso8601String());
  });

  test('an app that was never reset loses nothing', () async {
    final _Device device = await _device();
    final File media = await device.unknownMediaFile();
    final File draft = await device.write(
      p.join(draftsSubdir, '01J0000000000000000000000A$draftExtension'),
    );

    await device.sweep().sweep();

    expect(await media.exists(), isTrue);
    expect(await draft.exists(), isTrue);
    expect(device.values.snapshot, isNotEmpty);
  });

  test('a journal started after the reset is safe from the sweep', () async {
    final _Device device = await _device();
    await device.markReset();
    await writeSyncState(
      device.database,
      SyncStateKeys.syncEnabled,
      syncEnabledValue,
    );
    final FilesystemMediaStore store = device.store;
    final DriftJournalRepository journal = DriftJournalRepository(
      device.database,
      recorder: device.recorder,
    );
    final domain.MediaBlob photo = await store.putBytes(
      bytes: List<int>.generate(200, (int index) => index % 199),
      mime: 'image/jpeg',
      kind: domain.MediaKind.photo,
    );
    final domain.Day day = await journal.ensureDayForDate('2026-12-21');
    final domain.Entry entry = await journal.createEntry(
      dayId: day.id,
      type: domain.EntryType.text,
      textContent: 'The first line after the reset.',
    );
    await journal.addPhoto(entryId: entry.id, mediaId: photo.id, sortOrder: 0);
    final domain.MediaBlob arriving = await store.putBytes(
      bytes: List<int>.generate(200, (int index) => index % 197),
      mime: 'image/jpeg',
      kind: domain.MediaKind.photo,
    );
    final DateTime now = DateTime.now();
    final File draft = await device.write(
      p.join(draftsSubdir, '01J0000000000000000000000B$draftExtension'),
      modified: now,
    );
    final File capture = await device.write(
      p.join('tmp', 'voice_1766300000000.m4a'),
      modified: now,
    );
    final Map<String, String> keysBefore = device.values.snapshot;

    await device.sweep().sweep();

    expect(await File(store.absolutePath(photo)).exists(), isTrue);
    expect(await File(store.absolutePath(arriving)).exists(), isTrue);
    expect(await draft.exists(), isTrue);
    expect(await capture.exists(), isTrue);
    expect(
      (await device.database.select(device.database.mediaBlobs).get()).map(
        (MediaBlob blob) => blob.id,
      ),
      unorderedEquals(<String>[photo.id, arriving.id]),
    );
    expect(device.values.snapshot, keysBefore);
  });

  test('a journal erased from another device leaves its stuck files marked '
      'for the next open', () async {
    final _Device device = await _device();
    await device.values.write(KeyStore.journalKeysKey, '{"epoch":1}');
    await writeSyncState(
      device.database,
      SyncStateKeys.relayUrl,
      'https://relay.example',
    );
    await writeSyncState(
      device.database,
      SyncStateKeys.syncEnabled,
      syncEnabledValue,
    );
    final FilesystemMediaStore store = device.store;
    final domain.MediaBlob photo = await store.putBytes(
      bytes: List<int>.generate(200, (int index) => index % 193),
      mime: 'image/jpeg',
      kind: domain.MediaKind.photo,
    );
    final File photoFile = File(store.absolutePath(photo));
    await photoFile.setLastModified(
      DateTime.now().subtract(const Duration(hours: 1)),
    );
    await _makeReadOnly(photoFile.parent);

    await LocalJournalWipe(
      database: device.database,
      keyStore: KeyStore(_KeysThatWillNotClear(device.values)),
      deleteAll: JournalDeleteAllService(
        database: device.database,
        mediaRoot: device.mediaRoot,
      ),
    ).wipe();

    expect(await photoFile.exists(), isTrue);
    expect(device.values.snapshot, contains(KeyStore.journalKeysKey));
    expect(await device.marker(), isNotNull);

    await Process.run('chmod', <String>['755', photoFile.parent.path]);
    await device.sweep().sweep();

    expect(await photoFile.exists(), isFalse);
    expect(device.values.snapshot, isEmpty);
    expect(await device.marker(), isNull);
  });
}
