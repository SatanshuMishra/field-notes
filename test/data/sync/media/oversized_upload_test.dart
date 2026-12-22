import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/sync/engine/sync_engine.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/data/sync/media/network_policy.dart';
import 'package:field_notes/data/sync/media/upload_queue.dart';
import 'package:field_notes/data/sync/relay_client.dart';
import 'package:field_notes/domain/models/models.dart' as domain;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../../support/sync_overrides.dart';
import '../../../sync/support/relay_fixture.dart';

const int _tinyPart = 1024;
const int _overTheLimit = (maxUploadParts + 20) * _tinyPart;

final class _RecordingSender implements UploadSender {
  _RecordingSender(this._inner);

  final UploadSender _inner;
  final Set<String> sent = <String>{};

  @override
  Future<bool> holdsAll(PendingUpload upload) => _inner.holdsAll(upload);

  @override
  Future<void> sendParts(
    PendingUpload upload,
    List<int> indexes,
    UploadAnswer onAnswer,
  ) {
    sent.add(upload.blobId);
    return _inner.sendParts(upload, indexes, onAnswer);
  }
}

List<int> _bytes(int length, int seed) =>
    List<int>.generate(length, (int index) => (index * 7 + seed) % 251);

Future<bool> _uploaded(SyncTestDevice device, String blobId) async =>
    (await (device.database.select(
      device.database.syncMediaCache,
    )..where((t) => t.blobId.equals(blobId))).getSingleOrNull())?.uploaded ??
    false;

Future<domain.MediaBlob> _video(SyncTestMedia media, int length) =>
    media.store.putBytes(
      bytes: _bytes(length, length % 13),
      mime: 'video/mp4',
      kind: domain.MediaKind.video,
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late RelayFixture relay;
  late List<SyncTestDevice> devices;

  setUp(() async {
    relay = await RelayFixture.start(rateBurst: 1000);
    devices = <SyncTestDevice>[];
  });

  tearDown(() async {
    for (final SyncTestDevice device in devices) {
      await device.dispose();
    }
    await relay.dispose();
  });

  SyncTestDevice device(String name) {
    final SyncTestDevice created = SyncTestDevice(name);
    devices.add(created);
    return created;
  }

  test('a file too large for the server does not stop the rest', () async {
    final SyncTestDevice mac = await enrolDevice(relay, device('Mac'));
    final SyncTestMedia media = await SyncTestMedia.create(
      mac,
      partBytes: _tinyPart,
    );
    final domain.MediaBlob large = await _video(media, _overTheLimit);
    final domain.MediaBlob small = await _video(media, 3000);
    final Directory staleWorkCopy = Directory(
      p.join(uploadWorkRoot(media.root).path, large.id),
    );
    await staleWorkCopy.create(recursive: true);
    await File(p.join(staleWorkCopy.path, '0')).writeAsBytes(_bytes(10, 1));
    final RelayClient client = mac.relayClient(
      relay.baseUrl,
      await mac.deviceKeys(),
      (_) {},
    );
    final _RecordingSender sender = _RecordingSender(RelayUploadSender(client));

    await media.uploads.prepareAll();
    await media.uploads.prepare(large.id);
    await media.uploads.send(client, sender);

    expect(await _uploaded(mac, small.id), isTrue);
    expect(await _uploaded(mac, large.id), isFalse);
    expect(sender.sent, <String>{small.id});
    expect(
      (await mac.database.select(mac.database.syncUploads).get()).map(
        (SyncUpload row) => row.blobId,
      ),
      isNot(contains(large.id)),
    );
    expect(await staleWorkCopy.exists(), isFalse);
  });

  test('sync says a video is too long and carries on', () async {
    final SyncTestDevice mac = await enrolDevice(relay, device('Mac'));
    final SyncTestMedia media = await SyncTestMedia.create(
      mac,
      partBytes: _tinyPart,
    );
    final String accountId = relay.accountOf(await mac.deviceId());
    final domain.MediaBlob long = await _video(media, _overTheLimit);
    final domain.Day day = await mac.journal.ensureDayForDate('2026-12-21');
    await mac.journal.createEntry(
      dayId: day.id,
      type: domain.EntryType.video,
      mediaId: long.id,
    );
    await mac.journal.createEntry(
      dayId: day.id,
      type: domain.EntryType.text,
      textContent: 'A note written after the long video.',
    );
    final SyncEngine engine = mac.engine(media: media.source());
    await engine.start();

    expect(await engine.syncNow(), isTrue);

    expect(await mac.database.select(mac.database.syncOutbox).get(), isEmpty);
    expect(
      relay.app.database.count(
        'SELECT count(*) FROM records WHERE account_id = ?',
        <Object?>[accountId],
      ),
      greaterThan(0),
    );
    final SyncStatus? synced = await engine.status();
    expect(synced, isA<SyncedStatus>());
    expect((synced! as SyncedStatus).videosTooLong, 1);
    expect(await _uploaded(mac, long.id), isFalse);

    expect(await engine.syncNow(), isTrue);
    expect(await engine.status(), isA<SyncedStatus>());

    mac.network.kind = NetworkKind.offline;
    await eventually(() async => await engine.status() is OfflineStatus);
    expect(await engine.status(), isA<OfflineStatus>());
  });
}
