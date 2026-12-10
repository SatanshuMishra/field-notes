import 'package:drift/native.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/settings/drift_settings_repository.dart';
import 'package:field_notes/data/settings/journal_settings_store.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:flutter_test/flutter_test.dart';

JournalSettingsStore _storeFor(AppDatabase db) =>
    JournalSettingsStore(db, ChangeRecorder(db));

DriftSettingsRepository _settingsFor(AppDatabase db) =>
    DriftSettingsRepository(db, _storeFor(db));

Future<JournalSetting?> _row(AppDatabase db, String key) {
  return (db.select(
    db.journalSettings,
  )..where(($JournalSettingsTable t) => t.key.equals(key))).getSingleOrNull();
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'a picked land is stored per year in a synced journal setting',
    () async {
      final DriftSettingsRepository settings = _settingsFor(db);

      await settings.setYearLand(2027, 123456);

      expect(await settings.yearLands(), <int, int>{2027: 123456});
      final JournalSetting? row = await _row(db, 'meadow_land_2027');
      expect(row?.value, '123456');
      expect(row?.fieldClocks, isNot('{}'));
    },
  );

  test('a later pick for the same year replaces the earlier one', () async {
    final DriftSettingsRepository settings = _settingsFor(db);

    await settings.setYearLand(2027, 1);
    await settings.setYearLand(2027, 2);
    await settings.setYearLand(2028, 3);

    expect(await settings.yearLands(), <int, int>{2027: 2, 2028: 3});
  });

  test(
    'a stored land that is not a whole number from 0 to 4294967295 is skipped',
    () async {
      final JournalSettingsStore journal = _storeFor(db);
      await journal.put('meadow_land_2027', 'oak');
      await journal.put('meadow_land_2028', '4294967296');
      await journal.put('meadow_land_2029', '7');

      expect(await _settingsFor(db).yearLands(), <int, int>{2029: 7});
    },
  );

  test('a stored land under a key without a year is skipped', () async {
    final JournalSettingsStore journal = _storeFor(db);
    await journal.put('meadow_land_oak', '5');
    await journal.put('meadow_land_02027', '6');
    await journal.put('meadow_land_2030', '8');
    await journal.put('meadow_key', '9');

    expect(await _settingsFor(db).yearLands(), <int, int>{2030: 8});
  });

  test('a land outside 0 to 4294967295 is refused and not stored', () async {
    final DriftSettingsRepository settings = _settingsFor(db);

    await expectLater(settings.setYearLand(2027, -1), throwsArgumentError);
    await expectLater(
      settings.setYearLand(2027, 4294967296),
      throwsArgumentError,
    );

    expect(await _row(db, 'meadow_land_2027'), isNull);
    expect(await settings.yearLands(), isEmpty);
  });

  test('a used replay is remembered per year', () async {
    await _settingsFor(db).setMeadowReplayed(2026);

    expect(await _settingsFor(db).meadowReplayedYears(), <int>{2026});
    final JournalSetting? row = await _row(db, 'meadow_replayed_2026');
    expect(row?.value, 'true');
    expect(row?.fieldClocks, isNot('{}'));
  });

  test('a replay mark that does not hold true is not a used replay', () async {
    final JournalSettingsStore journal = _storeFor(db);
    await journal.put('meadow_replayed_2025', 'false');
    await journal.put('meadow_replayed_soon', 'true');
    await journal.put('meadow_replayed_2026', 'true');

    expect(await _settingsFor(db).meadowReplayedYears(), <int>{2026});
  });
}
