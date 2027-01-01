import 'package:field_notes/features/settings/settings_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'states/settings_states.dart';
import 'support/a11y_state.dart';
import 'support/reading_order.dart';

const Map<String, String> _tabStates = <String, String>{
  'b1-settings': 'Start syncing',
  'b6-settings-reminders': 'Daily reminder',
  'b7-settings-journal': 'Text size',
  'b8-settings-data': 'Reset application',
};

const List<TargetPlatform> _platforms = <TargetPlatform>[
  TargetPlatform.android,
  TargetPlatform.macOS,
];

Future<void> _sweep(
  WidgetTester tester,
  TargetPlatform platform,
  List<String> failures,
) async {
  for (final MapEntry<String, String> tab in _tabStates.entries) {
    final A11yState settings = settingsStates.firstWhere(
      (A11yState state) => state.id == tab.key,
    );
    for (double height = 640; height <= 1100; height += 20) {
      await settings.pump(tester);
      tester.view.physicalSize = Size(1280, height);
      tester.view.devicePixelRatio = 1;
      await tester.pumpAndSettle();
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find
            .ancestor(
              of: find.byKey(settingsTabContentKey),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      final double extent = scrollable.position.maxScrollExtent;
      for (double offset = 0; offset <= extent; offset += 40) {
        scrollable.position.jumpTo(offset);
        await tester.pump();
        final List<String> orphans = readingOrderOrphans(tester);
        if (orphans.isNotEmpty) {
          failures.add(
            '${platform.name} ${tab.key} height $height offset $offset: '
            '$orphans',
          );
        }
      }
    }
    await settings.pump(tester);
    expect(
      find.text(tab.value),
      findsOneWidget,
      reason: '${platform.name} ${tab.key}',
    );
  }
}

void main() {
  testWidgets(
    'MB1: Settings keeps every node in reading order at desktop window '
    'heights and scroll offsets',
    (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> failures = <String>[];
      for (final TargetPlatform platform in _platforms) {
        debugDefaultTargetPlatformOverride = platform;
        try {
          await _sweep(tester, platform, failures);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }
      expect(failures, isEmpty);
      handle.dispose();
    },
  );

  testWidgets(
    'MB2: the desktop Settings reads the kicker, the six sections, the title, '
    'then the groups',
    (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        for (final (String id, String title, List<String> groups)
            in <(String, String, List<String>)>[
              (
                'b7-settings-journal',
                'Journal',
                <String>['look', 'writing', 'performance'],
              ),
              ('b9-settings-about', 'About', <String>['updates', 'author']),
            ]) {
          await settingsStates
              .firstWhere((A11yState state) => state.id == id)
              .pump(tester);
          final List<String> labels = labelsInReadingOrder(tester);
          expect(labels, isNot(contains('preferences')), reason: id);
          expect(labels.take(8).toList(), <String>[
            'settings',
            'Journal',
            'Sync & storage',
            'Reminders & sound',
            'Voice',
            'Data',
            'About',
            title,
          ], reason: id);
          int previous = 7;
          for (final String group in groups) {
            final int index = labels.indexOf(group, previous + 1);
            expect(index, greaterThan(previous), reason: '$id $group');
            previous = index;
          }
          expect(readingOrderOrphans(tester), isEmpty, reason: id);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
      handle.dispose();
    },
  );
}
