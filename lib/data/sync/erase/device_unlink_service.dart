import 'dart:async';

import 'package:field_notes/data/crypto/device_keys.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/data/sync/erase/local_journal_wipe.dart';
import 'package:field_notes/data/sync/media/network_policy.dart';
import 'package:field_notes/data/sync/relay_client.dart';
import 'package:flutter/foundation.dart';

const Duration unregisterLimit = Duration(seconds: 10);

final class DeviceUnlinkService {
  DeviceUnlinkService({
    required AppDatabase database,
    required this._keyStore,
    required this._wipe,
    required this._network,
    this._clientFor = defaultRelayClient,
  }) : _db = database;

  final AppDatabase _db;
  final KeyStore _keyStore;
  final LocalJournalWipe _wipe;
  final NetworkMonitor _network;
  final RelayClientFactory _clientFor;

  Future<void> removeThisDevice({bool startAgain = false}) async {
    final String? address = await readSyncState(_db, SyncStateKeys.relayUrl);
    final DeviceKeys? device = await _keyStore.readDeviceKeys();
    await _wipe.wipe(
      startAgain: startAgain,
      afterErase: () => _unregisterBestEffort(address, device),
    );
  }

  Future<void> _unregisterBestEffort(
    String? address,
    DeviceKeys? device,
  ) async {
    if (address == null || device == null) {
      return;
    }
    final Uri? relayUrl = Uri.tryParse(address);
    if (relayUrl == null) {
      debugPrint('This device was reset without telling an unreadable server.');
      return;
    }
    try {
      if (await _network.current() == NetworkKind.offline) {
        return;
      }
      await _unregister(relayUrl, device).timeout(unregisterLimit);
    } on Exception catch (error) {
      debugPrint(
        'This device was reset but stays listed on the server: $error',
      );
    } on ArgumentError catch (error) {
      debugPrint('This device was reset but was not listed: $error');
    }
  }

  Future<void> _unregister(Uri relayUrl, DeviceKeys device) async {
    final RelayClient client = _clientFor(relayUrl, device);
    try {
      await DeviceService(
        database: _db,
        keyStore: _keyStore,
        client: client,
      ).remove(device.deviceId);
    } finally {
      client.close();
    }
  }
}
