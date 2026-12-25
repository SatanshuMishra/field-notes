import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/search/search_screen.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/search_harness.dart';

const double _ringReach = 5;

final Finder _firstRow = find.byKey(findResultRowKey('e1'));

bool _focusOnFirstRow(WidgetTester tester) {
  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) {
    return false;
  }
  final Element row = tester.element(_firstRow);
  bool inside = identical(focused, row);
  focused.visitAncestorElements((Element ancestor) {
    if (identical(ancestor, row)) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

void main() {
  testWidgets(
    'a focused result row shows its whole ring and keeps its place',
    (WidgetTester tester) async {
      final FocusHighlightStrategy previous =
          FocusManager.instance.highlightStrategy;
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy = previous);
      await tester.pumpWidget(
        searchHarness(
          const SearchScreen(),
          overrides: <Override>[
            allDaysProvider.overrideWith(
              (_) => Stream<List<Day>>.value(<Day>[
                dayOf('2026-07-15', id: 'd1', mood: Mood.happy),
                dayOf('2026-07-14', id: 'd2', mood: Mood.calm),
              ]),
            ),
            searchAllEntriesProvider.overrideWith(
              (_) => Stream<List<Entry>>.value(<Entry>[
                entryOf(dayId: 'd1', id: 'e1', textContent: 'Rainy walk'),
                entryOf(dayId: 'd2', id: 'e2', textContent: 'Sunny picnic'),
              ]),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Notes'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(findShowButtonKey));
      await tester.pumpAndSettle();

      final Rect row = tester.getRect(_firstRow);
      for (int press = 0; press < 12; press++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        if (_focusOnFirstRow(tester)) {
          break;
        }
      }
      expect(
        _focusOnFirstRow(tester),
        isTrue,
        reason: 'Tab never reached a result row',
      );

      final Rect list = tester.getRect(find.byKey(findResultsScrollKey));
      final Rect ring = tester.getRect(_firstRow).inflate(_ringReach);
      expect(tester.getRect(_firstRow), row);
      expect(list.left, lessThanOrEqualTo(ring.left));
      expect(list.right, greaterThanOrEqualTo(ring.right));
      expect(list.top, lessThanOrEqualTo(ring.top));
      expect(list.bottom, greaterThanOrEqualTo(ring.bottom));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
