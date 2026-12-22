import 'package:field_notes/features/reminders/reminder_scheduler.dart';
import 'package:flutter/foundation.dart';

typedef JournalResetStep = Future<void> Function({required bool startAgain});

final class ApplicationReset {
  const ApplicationReset({required this._reminders});

  final ReminderScheduler _reminders;

  Future<void> reset(JournalResetStep journalStep) async {
    await journalStep(startAgain: true);
    try {
      await _reminders.cancel();
    } on Exception catch (error) {
      debugPrint('Reset could not cancel reminders: $error');
    }
  }
}
