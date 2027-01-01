import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/shell/bottom_bar_shell.dart';
import 'package:field_notes/app/shell/shell_destination.dart';
import 'package:field_notes/app/shell/sidebar_shell.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart' show EntryType;
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/calendar/calendar.dart';
import 'package:field_notes/features/capture/core/capture.dart'
    show CaptureRoute, CaptureRouteRegistry, captureRoutesProvider;
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/search/search.dart';
import 'package:field_notes/features/settings/settings.dart';
import 'package:field_notes/features/settings/widgets/settings_phone_pages.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/features/streak/streak.dart';
import 'package:field_notes/features/today/today.dart';
import 'package:field_notes/state/settings_providers.dart';

import 'support/app_shell_harness.dart';

Finder _body(ShellDestination d) => find.byKey(ValueKey<ShellDestination>(d));

const Size _phoneSurface = Size(440, 900);

List<Override> _loadedSettings() => <Override>[
  appSettingsProvider.overrideWith(
    (Ref ref) => Stream<AppSettings>.value(AppSettings.defaults),
  ),
];

void _holdStill(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void _expectLoadedSettingsScreen({
  required Finder navigation,
  required Finder opened,
  String heading = 'Settings',
}) {
  expect(find.byType(SettingsScreen), findsOneWidget);
  expect(find.byType(CrossHatchPlaceholder), findsNothing);
  expect(find.text(heading), findsOneWidget);
  expect(navigation, findsOneWidget);
  expect(opened, findsOneWidget);
}

void main() {
  group('AppShell on macOS', () {
    testWidgets('mounts the sidebar shell with the Today screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester, const AppShell());

      expect(find.byType(SidebarShell), findsOneWidget);
      expect(find.byType(BottomBarShell), findsNothing);
      expect(_body(ShellDestination.today), findsOneWidget);
      expect(find.byType(TodayScreen), findsOneWidget);
    });

    testWidgets('selecting the calendar rail renders the calendar screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester, const AppShell());

      await tester.tap(find.byKey(const ValueKey<String>('rail-calendar')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(CalendarScreen), findsOneWidget);
      expect(find.byType(TodayScreen), findsNothing);
    });

    testWidgets('selecting the garden rail renders the garden screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester, const AppShell());

      await tester.tap(find.byKey(const ValueKey<String>('rail-garden')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(GardenScreen), findsOneWidget);
    });

    testWidgets('selecting the search rail renders the search screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester, const AppShell());

      await tester.tap(find.byKey(const ValueKey<String>('rail-search')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SearchScreen), findsOneWidget);
    });

    testWidgets('the settings button renders the loaded settings screen', (
      WidgetTester tester,
    ) async {
      _holdStill(tester);
      await pumpShell(tester, const AppShell(), overrides: _loadedSettings());

      await tester.tap(find.byKey(const ValueKey<String>('settings-button')));
      await tester.pumpAndSettle();

      _expectLoadedSettingsScreen(
        navigation: find.byKey(settingsTabRailKey),
        opened: find.byType(JournalSection),
        heading: 'settings',
      );
      expect(find.text('preferences'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(settingsContentTitleKey),
          matching: find.text('Journal'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('surfaces the real streak pill in the sidebar', (
      WidgetTester tester,
    ) async {
      await pumpShell(tester, const AppShell());

      expect(
        find.descendant(
          of: find.byType(SidebarShell),
          matching: find.byType(StreakPill),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<StreakPill>(find.byType(StreakPill)).form,
        StreakPillForm.sidebar,
      );
      expect(find.text('0 days'), findsOneWidget);
    });
  });

  group('AppShell on Android', () {
    testWidgets('mounts the bottom bar shell with the Today screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(
        tester,
        const AppShell(),
        platform: TargetPlatform.android,
        surface: _phoneSurface,
      );

      expect(find.byType(BottomBarShell), findsOneWidget);
      expect(find.byType(SidebarShell), findsNothing);
      expect(find.byType(TodayScreen), findsOneWidget);
    });

    testWidgets('selecting the garden tab renders the garden screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(
        tester,
        const AppShell(),
        platform: TargetPlatform.android,
        surface: _phoneSurface,
      );

      await tester.tap(find.byKey(const ValueKey<String>('tab-garden')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(GardenScreen), findsOneWidget);
      expect(find.byType(TodayScreen), findsNothing);
    });

    testWidgets('selecting the search tab renders the search screen', (
      WidgetTester tester,
    ) async {
      await pumpShell(
        tester,
        const AppShell(),
        platform: TargetPlatform.android,
        surface: _phoneSurface,
      );

      await tester.tap(find.byKey(const ValueKey<String>('tab-search')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SearchScreen), findsOneWidget);
    });

    testWidgets('the gear renders the loaded settings screen', (
      WidgetTester tester,
    ) async {
      _holdStill(tester);
      await pumpShell(
        tester,
        const AppShell(),
        platform: TargetPlatform.android,
        surface: _phoneSurface,
        overrides: _loadedSettings(),
      );

      await tester.tap(find.byKey(const ValueKey<String>('gear-button')));
      await tester.pumpAndSettle();

      _expectLoadedSettingsScreen(
        navigation: find.byType(SettingsSectionList),
        opened: find.byKey(settingsTabKey(SettingsTab.journal)),
        heading: 'preferences',
      );
    });

    testWidgets('the center capture invokes the injected callback', (
      WidgetTester tester,
    ) async {
      int captures = 0;
      await pumpShell(
        tester,
        AppShell(onCapturePressed: () => captures++),
        platform: TargetPlatform.android,
        surface: _phoneSurface,
      );

      await tester.tap(find.byKey(const ValueKey<String>('capture-button')));
      expect(captures, 1);
    });

    testWidgets('a log opened after midnight is filed under the new day', (
      WidgetTester tester,
    ) async {
      DateTime now = DateTime(2026, 11, 9, 23, 58);
      final List<String> openedFor = <String>[];
      await pumpShell(
        tester,
        const AppShell(),
        platform: TargetPlatform.android,
        surface: _phoneSurface,
        overrides: <Override>[
          todayClockProvider.overrideWithValue(() => now),
          captureRoutesProvider.overrideWithValue(
            CaptureRouteRegistry.empty.withRoute(
              CaptureRoute(
                type: EntryType.text,
                open: (BuildContext context, String date) async {
                  openedFor.add(date);
                  return null;
                },
              ),
            ),
          ),
        ],
      );

      now = DateTime(2026, 11, 10, 0, 3);
      await tester.pump(const Duration(minutes: 5));
      await tester.tap(find.byKey(const ValueKey<String>('capture-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Write a note'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(openedFor, <String>['2026-11-10']);
    });
  });
}
