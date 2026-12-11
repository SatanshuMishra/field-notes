import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/features/reminders/reminder_scheduler.dart';

typedef JournalResetStep = Future<void> Function();

final class ApplicationReset {
  const ApplicationReset({
    required AppDatabase database,
    required this._reminders,
  }) : _db = database;

  final AppDatabase _db;
  final ReminderScheduler _reminders;

  Future<void> reset(JournalResetStep journalStep) async {
    await journalStep();
    await _db.delete(_db.settings).go();
    await _reminders.cancel();
  }
}
