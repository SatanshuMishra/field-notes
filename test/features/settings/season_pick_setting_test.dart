import 'package:drift/native.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/settings/drift_settings_repository.dart';
import 'package:field_notes/data/settings/journal_settings_store.dart';
import 'package:field_notes/data/settings/settings_keys.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';

DriftSettingsRepository _settingsFor(AppDatabase db) =>
    DriftSettingsRepository(db, JournalSettingsStore(db, ChangeRecorder(db)));

void main() {
  test(
    'the season pick defaults to follows the year and is read back',
    () async {
      final AppDatabase db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final DriftSettingsRepository first = _settingsFor(db);

      expect((await first.load()).meadowSeasonPick, SeasonPick.followsYear);
      expect(AppSettings.defaults.meadowSeasonPick, SeasonPick.followsYear);

      await first.setMeadowSeasonPick(SeasonPick.winter);
      final DriftSettingsRepository second = _settingsFor(db);

      expect((await second.load()).meadowSeasonPick, SeasonPick.winter);
      expect(SeasonPick.values, <SeasonPick>[
        SeasonPick.followsYear,
        SeasonPick.spring,
        SeasonPick.summer,
        SeasonPick.autumn,
        SeasonPick.winter,
      ]);
    },
  );

  test('an unknown stored season pick reads as follows the year', () async {
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: SettingsKeys.meadowSeasonPick,
            value: 'monsoon',
          ),
        );

    expect(
      (await _settingsFor(db).load()).meadowSeasonPick,
      SeasonPick.followsYear,
    );
  });
}
