import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/settings/journal_data_controller.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:field_notes/features/settings/settings_providers.dart';
import 'package:field_notes/features/settings/settings_screen.dart';
import 'package:field_notes/features/settings/widgets/delete_all_dialog.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/sync_overrides.dart';
import 'support/fake_settings_repository.dart';
import 'support/recording_reminder_scheduler.dart';
import 'support/settings_harness.dart';

void main() {
  testWidgets('a failed reset shows its message inside the phone view', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(411, 869);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final FakeSettingsDataController controller = FakeSettingsDataController(
      resetResult: const DataActionFailed(resetFailedMessage),
    );
    await tester.pumpWidget(
      settingsFeatureHarness(
        const SettingsScreen(),
        scrollable: false,
        overrides: <Override>[
          settingsRepositoryProvider.overrideWithValue(
            FakeSettingsRepository(),
          ),
          appSettingsProvider.overrideWith(
            (Ref ref) => Stream<AppSettings>.value(AppSettings.defaults),
          ),
          entriesForDateProvider.overrideWith(
            (Ref ref, String date) =>
                Stream<List<Entry>>.value(const <Entry>[]),
          ),
          reminderClockProvider.overrideWithValue(
            () => DateTime(2026, 7, 20, 9),
          ),
          reminderSchedulerProvider.overrideWithValue(
            RecordingReminderScheduler(),
          ),
          settingsDataControllerProvider.overrideWith(
            (Ref ref) async => controller,
          ),
          ...syncOffOverrides(),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(settingsTabKey(SettingsTab.data)));
    await tester.pumpAndSettle();
    final Finder reset = find.widgetWithText(SettingsActionButton, 'Reset');
    await tester.scrollUntilVisible(
      reset,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(resetWordFieldKey),
        matching: find.byType(EditableText),
      ),
      'delete',
    );
    await tester.pump();
    await tester.tap(find.byKey(resetConfirmKey));
    await tester.pumpAndSettle();

    expect(controller.resetChoices, <ResetChoice>[ResetChoice.thisDevice]);
    final Finder notice = find.text(resetFailedMessage);
    expect(notice, findsOneWidget);
    final Rect rect = tester.getRect(notice);
    expect(rect.top, greaterThan(869 / 2));
    expect(rect.bottom, lessThanOrEqualTo(869));
  });
}
