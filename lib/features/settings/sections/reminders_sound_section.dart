import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/reminders/notifications_off_notice.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/reminders/reminder_scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings_controller.dart';
import '../settings_feedback.dart';
import '../settings_providers.dart';
import '../widgets/reminder_schedule_picker.dart';
import '../widgets/reminder_time_sheet.dart';

typedef TimeOfDayPicker = Future<TimeOfDay?> Function(
  BuildContext context,
  TimeOfDay initial,
);

Future<TimeOfDay?> showSettingsTimePicker(
  BuildContext context,
  TimeOfDay initial,
) {
  if (resolveShellLayout(Theme.of(context).platform) == ShellLayout.bottomBar) {
    return showReminderTimeSheet(context, initial);
  }
  return showTimePicker(context: context, initialTime: initial);
}

class RemindersSoundSection extends ConsumerWidget {
  const RemindersSoundSection({
    super.key,
    required this.settings,
    required this.onFeedback,
    this.pickTime = showSettingsTimePicker,
  });

  final AppSettings settings;
  final SettingsFeedbackSink onFeedback;
  final TimeOfDayPicker pickTime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool notificationsOff =
        settings.reminderEnabled &&
        ref.watch(reminderPermissionStatusProvider).value ==
            ReminderPermission.denied;
    return SettingsSection.grouped(
      groups: <SettingsGroup>[
        SettingsGroup(
          label: 'daily nudge',
          rows: <Widget>[
            SettingsFieldRow(
              label: 'Daily reminder',
              description:
                  'A gentle nudge to reflect, skipped once the day has its '
                  'bloom and a log.',
              control: SettingsToggle(
                semanticLabel: 'Daily reminder',
                value: settings.reminderEnabled,
                onChanged: (bool value) => _setReminderEnabled(ref, value),
              ),
            ),
            ReminderSchedulePicker(
              schedule: settings.reminderSchedule,
              customTime: settings.reminderTime,
              onSchedule: (ReminderSchedule value) => _apply(
                ref,
                () => ref
                    .read(settingsControllerProvider)
                    .setReminderSchedule(value),
              ),
              onCustomTime: () => _chooseTime(context, ref),
            ),
            if (notificationsOff)
              NotificationsOffNotice(onFeedback: onFeedback),
          ],
        ),
        SettingsGroup(
          label: 'while recording',
          rows: <Widget>[
            SettingsFieldRow(
              label: 'Reflection question',
              description:
                  'Show a gentle prompt when recording voice or video.',
              control: SettingsToggle(
                semanticLabel: 'Reflection question',
                value: settings.reflectionPromptsEnabled,
                onChanged: (bool value) => _apply(
                  ref,
                  () => ref
                      .read(settingsControllerProvider)
                      .setReflectionPromptsEnabled(value),
                ),
              ),
            ),
          ],
        ),
        SettingsGroup(
          label: 'sound',
          rows: <Widget>[
            SettingsFieldRow(
              label: 'Sound effects',
              description: 'Soft sounds when you plant a mood, keep a recording or turn to another day.',
              control: SettingsToggle(
                semanticLabel: 'Sound effects',
                value: settings.soundEnabled,
                onChanged: (bool value) => _apply(
                  ref,
                  () => ref
                      .read(settingsControllerProvider)
                      .setSoundEnabled(value),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _chooseTime(BuildContext context, WidgetRef ref) async {
    final SettingsController controller = ref.read(settingsControllerProvider);
    final TimeOfDay? picked = await pickTime(
      context,
      TimeOfDay(
        hour: settings.reminderTime.hour,
        minute: settings.reminderTime.minute,
      ),
    );
    if (picked == null) {
      return;
    }
    final bool kept = await _apply(
      ref,
      () => controller.setReminderSchedule(ReminderSchedule.custom),
    );
    if (!kept) {
      return;
    }
    await _apply(
      ref,
      () => controller.setReminderTime(
        ReminderTime(hour: picked.hour, minute: picked.minute),
      ),
    );
  }

  Future<void> _setReminderEnabled(WidgetRef ref, bool value) async {
    final SettingsController controller = ref.read(settingsControllerProvider);
    final ReminderPermissionStatus permission = ref.read(
      reminderPermissionStatusProvider.notifier,
    );
    final bool saved = await _apply(
      ref,
      () => controller.setReminderEnabled(value),
    );
    if (saved && value) {
      await permission.requestUnlessGranted();
    }
  }

  Future<bool> _apply(
    WidgetRef ref,
    Future<SettingsWriteResult> Function() action,
  ) async {
    final SettingsWriteResult result = await action();
    if (result is SettingsWriteFailed) {
      onFeedback(result.message);
      return false;
    }
    return true;
  }
}
