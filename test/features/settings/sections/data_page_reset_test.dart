import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/data/sync/erase/device_unlink_service.dart';
import 'package:field_notes/data/sync/erase/journal_erase_service.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/settings/sections/data_section.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:field_notes/features/settings/settings_providers.dart';
import 'package:field_notes/features/settings/settings_screen.dart';
import 'package:field_notes/features/settings/widgets/delete_all_dialog.dart';
import 'package:field_notes/features/settings/widgets/settings_notice.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/sync_overrides.dart';
import '../support/fake_settings_repository.dart';
import '../support/recording_reminder_scheduler.dart';
import '../support/settings_harness.dart';

const Size _desktop = Size(1280, 800);
const String _freedNotice = 'Freed 14 MB: 9 leftover files deleted';

final Finder _resetButton = find.widgetWithText(SettingsActionButton, 'Reset');

final class _SyncServiceCalls {
  int unlink = 0;
  int erase = 0;
}

List<Override> _syncServicesRecordedIn(_SyncServiceCalls calls) => <Override>[
  deviceUnlinkServiceProvider.overrideWith((Ref ref) async {
    calls.unlink++;
    throw StateError('the reset dialog must not remove this device itself');
  }),
  journalEraseServiceProvider.overrideWith((Ref ref) async {
    calls.erase++;
    throw StateError('the reset dialog must not erase everywhere itself');
  }),
];

Future<void> _pumpData(
  WidgetTester tester, {
  required FakeSettingsDataController controller,
  required bool syncOn,
  List<Override> extra = const <Override>[],
}) async {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        settingsDataControllerProvider.overrideWith(
          (Ref ref) async => controller,
        ),
        if (syncOn)
          ...syncOnOverrides(status: SyncedStatus(DateTime.utc(2026, 6, 10)))
        else
          ...syncOffOverrides(),
        ...extra,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: DataSection(onFeedback: (String _) {}),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'the Data page reads Export, Free up space and Reset with no trailing dots',
    (WidgetTester tester) async {
      await _pumpData(
        tester,
        controller: FakeSettingsDataController(),
        syncOn: false,
      );

      for (final String label in <String>['Export', 'Free up space', 'Reset']) {
        expect(
          find.widgetWithText(SettingsActionButton, label),
          findsOneWidget,
          reason: label,
        );
      }
      final Map<String, String> descriptions = <String, String>{
        'Free up space':
            'Delete photo, video and voice files left behind by entries you '
            'deleted. Entries you keep are not touched.',
        'Reset application':
            'Erase every entry, photo, mood and setting on this device, then '
            'start again from the welcome screen.',
      };
      for (final MapEntry<String, String> row in descriptions.entries) {
        expect(
          find.ancestor(
            of: find.text(row.value),
            matching: find.ancestor(
              of: find.text(row.key).first,
              matching: find.byType(SettingsFieldRow),
            ),
          ),
          findsOneWidget,
          reason: row.key,
        );
      }
      final Iterable<String> words = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(DataSection),
              matching: find.byType(Text),
            ),
          )
          .map((Text text) => text.data ?? text.textSpan?.toPlainText() ?? '');
      expect(words, isNotEmpty);
      expect(words.where((String text) => text.endsWith('…')), isEmpty);
    },
  );

  testWidgets(
    'Reset asks Reset Field Notes? with Reset application and Keep my journal',
    (WidgetTester tester) async {
      await _pumpData(
        tester,
        controller: FakeSettingsDataController(),
        syncOn: false,
      );

      await tester.tap(_resetButton);
      await tester.pumpAndSettle();

      expect(find.text('Reset Field Notes?'), findsOneWidget);
      expect(
        find.text(
          'This erases every entry, photo, mood and setting on this device, '
          'then Field Notes starts again from the welcome screen, like a new '
          "install. It can't be undone.",
        ),
        findsOneWidget,
      );
      final StickerButton confirm = tester.widget<StickerButton>(
        find.byKey(confirmDialogConfirmKey),
      );
      expect(confirm.label, 'Reset application');
      expect(confirm.variant, StickerButtonVariant.danger);
      expect(
        find.descendant(
          of: find.byKey(confirmDialogCancelKey),
          matching: find.text('Keep my journal'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'with sync on the two choices read Reset this device and Delete everywhere, then reset',
    (WidgetTester tester) async {
      await _pumpData(
        tester,
        controller: FakeSettingsDataController(),
        syncOn: true,
      );

      await tester.tap(_resetButton);
      await tester.pumpAndSettle();

      final Finder dialog = find.byType(SyncDeleteAllDialog);
      expect(dialog, findsOneWidget);
      Finder inDialog(String text) =>
          find.descendant(of: dialog, matching: find.text(text));
      expect(inDialog('Reset Field Notes'), findsOneWidget);
      expect(inDialog('Reset this device'), findsWidgets);
      expect(
        inDialog(
          'Erases the journal, keys and media here, then starts again from '
          'the welcome screen. Your other devices and your server keep '
          'everything.',
        ),
        findsOneWidget,
      );
      expect(inDialog('Delete everywhere, then reset'), findsWidgets);
      expect(
        inDialog(
          'Erases the journal from your server and every device the next '
          'time they connect, then starts this device again from the welcome '
          "screen. This can't be undone.",
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(removeFromThisDeviceKey),
          matching: find.text('Reset this device'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(deleteEverywhereKey),
          matching: find.text('Delete everywhere, then reset'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('each sync reset choice asks for its own reset', (
    WidgetTester tester,
  ) async {
    final FakeSettingsDataController controller = FakeSettingsDataController();
    final _SyncServiceCalls calls = _SyncServiceCalls();
    await _pumpData(
      tester,
      controller: controller,
      syncOn: true,
      extra: _syncServicesRecordedIn(calls),
    );

    await tester.tap(_resetButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(removeFromThisDeviceKey));
    await tester.pumpAndSettle();

    expect(find.byType(SyncDeleteAllDialog), findsNothing);
    expect(controller.resetChoices, <ResetChoice>[ResetChoice.thisDevice]);

    await tester.tap(_resetButton);
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(SyncFlowField),
            matching: find.byType(EditableText),
          )
          .first,
      deleteEverywhereWord,
    );
    await tester.pump();
    await tester.tap(find.byKey(deleteEverywhereKey));
    await tester.pumpAndSettle();

    expect(find.byType(SyncDeleteAllDialog), findsNothing);
    expect(controller.resetChoices, <ResetChoice>[
      ResetChoice.thisDevice,
      ResetChoice.everywhere,
    ]);
    expect(calls.unlink, 0);
    expect(calls.erase, 0);
  });

  testWidgets(
    'a settings result shows as the bottom toast, never the top banner',
    (WidgetTester tester) async {
      tester.view.physicalSize = _desktop;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FakeSettingsDataController controller = FakeSettingsDataController(
        reclaimResult: const DataActionSucceeded(_freedNotice),
      );
      await tester.pumpWidget(
        settingsFeatureHarness(
          Theme(
            data: fieldNotesTheme(platform: TargetPlatform.macOS),
            child: const SettingsScreen(),
          ),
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
              () => DateTime(2026, 6, 10, 12),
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

      await tester.tap(
        find.widgetWithText(SettingsActionButton, 'Free up space'),
      );
      await tester.pumpAndSettle();

      expect(controller.reclaimCalls, 1);
      final Finder toast = find.text(_freedNotice);
      expect(toast, findsOneWidget);
      expect(tester.getRect(toast).top, greaterThan(_desktop.height / 2));
      expect(find.byType(SettingsNotice), findsNothing);
    },
  );
}
