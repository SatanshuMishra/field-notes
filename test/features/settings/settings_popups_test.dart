import 'dart:async';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/reminders/reminder_scheduler.dart';
import 'package:field_notes/features/settings/sections/sync_storage_section.dart';
import 'package:field_notes/features/settings/widgets/delete_all_dialog.dart';
import 'package:field_notes/features/sync/ui/device_list.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/sync_overrides.dart';
import 'support/fake_settings_repository.dart';
import 'support/recording_reminder_scheduler.dart';

const Size _desktop = Size(1280, 900);
const Size _phone = Size(412, 900);

final class _Host {
  BuildContext? context;
  WidgetRef? ref;
}

@immutable
final class _Popup {
  const _Popup({
    required this.name,
    required this.open,
    required this.safe,
    required this.action,
  });

  final String name;
  final Future<void> Function(WidgetTester tester, _Host host) open;
  final Finder safe;
  final Finder action;
}

@immutable
final class _Window {
  const _Window({
    required this.width,
    required this.radius,
    required this.titleStyle,
    required this.padding,
  });

  final double width;
  final BorderRadius radius;
  final TextStyle titleStyle;
  final Offset padding;

  @override
  bool operator ==(Object other) =>
      other is _Window &&
      other.width == width &&
      other.radius == radius &&
      other.titleStyle == titleStyle &&
      other.padding == padding;

  @override
  int get hashCode => Object.hash(width, radius, titleStyle, padding);

  @override
  String toString() =>
      '_Window(width: $width, radius: $radius, title: $titleStyle, '
      'padding: $padding)';
}

List<JournalDevice> _devices() {
  final DateTime now = DateTime.now().toUtc();
  return <JournalDevice>[
    JournalDevice(
      deviceId: 'this',
      name: 'Field phone',
      createdAt: now.subtract(const Duration(days: 30)),
      lastSeenAt: now,
      isThisDevice: true,
    ),
    JournalDevice(
      deviceId: 'mac',
      name: 'MacBook Air',
      createdAt: now.subtract(const Duration(days: 20)),
      lastSeenAt: now.subtract(const Duration(days: 2)),
      isThisDevice: false,
    ),
  ];
}

List<Override> _overrides({FakeBatterySettings? battery}) => <Override>[
  for (final Override override in syncOnOverrides(
    status: SyncedStatus(DateTime.now().toUtc()),
    devices: _devices(),
    battery: battery,
  ))
    if (override.origin != syncEnabledProvider) override,
  syncEnabledProvider.overrideWith((Ref ref) => Stream<bool>.value(false)),
  settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
  reminderSchedulerProvider.overrideWithValue(
    RecordingReminderScheduler(permission: ReminderPermission.granted),
  ),
];

Future<_Host> _pumpHost(
  WidgetTester tester,
  TargetPlatform platform, {
  required Size window,
  FakeBatterySettings? battery,
}) async {
  tester.view.physicalSize = window;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _Host host = _Host();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _overrides(battery: battery),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: Scaffold(
          body: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? _) {
              host
                ..context = context
                ..ref = ref;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: DeviceList(onFeedback: (String _) {}),
              );
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return host;
}

Future<void> _onPlatform(
  TargetPlatform platform,
  Future<void> Function() body,
) async {
  debugDefaultTargetPlatformOverride = platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

final List<_Popup> _popups = <_Popup>[
  _Popup(
    name: 'delete',
    open: (WidgetTester tester, _Host host) async {
      unawaited(confirmDeleteAll(host.context!));
      await tester.pumpAndSettle();
    },
    safe: find.byKey(resetKeepKey),
    action: find.byKey(resetConfirmKey),
  ),
  _Popup(
    name: 'remove device',
    open: (WidgetTester tester, _Host host) async {
      await tester.tap(find.byKey(deviceRowKey('mac')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(deviceRemoveKey('mac')));
      await tester.pumpAndSettle();
    },
    safe: find.byKey(confirmDialogCancelKey),
    action: find.byKey(confirmDialogConfirmKey),
  ),
  _Popup(
    name: 'change address',
    open: (WidgetTester tester, _Host host) async {
      unawaited(
        showSyncFlow<void>(
          host.context!,
          builder: (BuildContext _) => const ChangeServerAddressFlow(),
        ),
      );
      await tester.pumpAndSettle();
    },
    safe: find.text(syncCancelLabel),
    action: find.text(changeLabel),
  ),
  _Popup(
    name: 'battery',
    open: (WidgetTester tester, _Host host) async {
      unawaited(showBackgroundUploadsSheet(host.context!, host.ref!));
      await tester.pumpAndSettle();
    },
    safe: find.text(notNowLabel),
    action: find.text(openBatterySettingsLabel),
  ),
];

Finder _titleOf(WidgetTester tester) => find.descendant(
  of: find.byType(ConfirmFrame),
  matching: find.text(
    tester.widget<ConfirmFrame>(find.byType(ConfirmFrame)).title,
  ),
);

_Window _measure(WidgetTester tester) {
  final Finder title = _titleOf(tester);
  final Finder card = find
      .ancestor(of: title, matching: find.byType(StickerCard))
      .first;
  final Rect cardRect = tester.getRect(card);
  final Rect titleRect = tester.getRect(title);
  return _Window(
    width: cardRect.width,
    radius: tester.widget<StickerCard>(card).borderRadius,
    titleStyle: tester.widget<Text>(title).style!,
    padding: titleRect.topLeft - cardRect.topLeft,
  );
}

bool _dimsWholeWindow(WidgetTester tester) {
  final Color dimming = confirmDimming();
  final Finder dims = find.byWidgetPredicate(
    (Widget widget) =>
        (widget is ModalBarrier && widget.color == dimming) ||
        (widget is ColoredBox && widget.color == dimming),
  );
  return dims
      .evaluate()
      .map((Element element) => tester.getRect(find.byWidget(element.widget)))
      .any((Rect rect) => rect == Offset.zero & _desktop);
}

bool _holdsFocus(WidgetTester tester, Finder finder) {
  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) {
    return false;
  }
  final Element target = tester.element(finder);
  bool inside = identical(focused, target);
  (focused as Element).visitAncestorElements((Element ancestor) {
    inside = inside || identical(ancestor, target);
    return !inside;
  });
  return inside;
}

void main() {
  testWidgets('the settings pop-ups share one window on desktop', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.windows,
      TargetPlatform.macOS,
    ]) {
      await _onPlatform(platform, () async {
        final Map<String, _Window> windows = <String, _Window>{};
        for (final _Popup popup in _popups) {
          final _Host host = await _pumpHost(
            tester,
            platform,
            window: _desktop,
          );
          await popup.open(tester, host);
          final String reason = '$platform ${popup.name}';

          expect(find.byType(ConfirmFrame), findsOneWidget, reason: reason);
          expect(find.byType(PhoneSheet), findsNothing, reason: reason);
          windows[popup.name] = _measure(tester);
          expect(_dimsWholeWindow(tester), isTrue, reason: reason);

          final Rect safe = tester.getRect(popup.safe);
          final Rect action = tester.getRect(popup.action);
          expect(
            safe.center.dy,
            moreOrLessEquals(action.center.dy, epsilon: 1),
          );
          if (platform == TargetPlatform.windows) {
            expect(action.right, lessThan(safe.left), reason: reason);
          } else {
            expect(safe.right, lessThan(action.left), reason: reason);
          }

          await tester.tap(popup.safe);
          await tester.pumpAndSettle();
          expect(find.byType(ConfirmFrame), findsNothing, reason: reason);
        }

        final _Window first = windows.values.first;
        expect(first.width, confirmDialogWidth, reason: '$platform');
        expect(
          first.padding,
          const Offset(confirmDialogPadding, confirmDialogPadding),
          reason: '$platform',
        );
        for (final MapEntry<String, _Window> entry in windows.entries) {
          expect(entry.value, first, reason: '$platform ${entry.key}');
        }
      });
    }
  });

  testWidgets('the battery question is the confirmation dialog', (
    WidgetTester tester,
  ) async {
    await _onPlatform(TargetPlatform.android, () async {
      final FakeBatterySettings battery = FakeBatterySettings();
      final _Host host = await _pumpHost(
        tester,
        TargetPlatform.android,
        window: _phone,
        battery: battery,
      );

      unawaited(afterSyncTurnedOn(host.context!, host.ref!));
      await tester.pumpAndSettle();

      final Finder sheet = find.byType(PhoneSheet);
      expect(sheet, findsOneWidget);
      expect(
        find.ancestor(of: sheet, matching: find.byType(ConfirmFrame)),
        findsOneWidget,
      );
      expect(find.byType(SyncFlowFrame), findsNothing);
      expect(
        tester.widget<ConfirmFrame>(find.byType(ConfirmFrame)).title,
        backgroundUploadsTitle,
      );
      expect(find.text(backgroundUploadsMessage), findsOneWidget);
      expect(
        find.descendant(
          of: sheet,
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is StickerButton &&
                widget.variant == StickerButtonVariant.danger,
          ),
        ),
        findsNothing,
      );

      final Finder notNow = find.byKey(confirmDialogCancelKey);
      final Finder open = find.byKey(confirmDialogConfirmKey);
      expect(
        find.descendant(of: notNow, matching: find.text(notNowLabel)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: open,
          matching: find.text(openBatterySettingsLabel),
        ),
        findsOneWidget,
      );
      expect(_holdsFocus(tester, notNow), isTrue);
      expect(
        tester.getRect(open).bottom,
        lessThanOrEqualTo(tester.getRect(notNow).top),
      );

      await tester.tap(open);
      await tester.pumpAndSettle();

      expect(find.byType(PhoneSheet), findsNothing);
      expect(battery.opens, 1);
    });
  });
}
