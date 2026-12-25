import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_filter.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/search_harness.dart';

const int _logCount = 45;

FindResults _shortLogs() {
  final List<Day> days = <Day>[
    for (int index = 1; index <= _logCount; index++)
      dayOf('2026-10-${index.toString().padLeft(2, '0')}', mood: Mood.calm),
  ];
  final List<Entry> entries = <Entry>[
    for (int index = 0; index < _logCount; index++)
      entryOf(
        dayId: days[index].id,
        id: 'log-$index',
        textContent: 'Calm',
        createdAt: index,
      ),
  ];
  return findResults(days, entries, FindPicks.none, FindSort.newestFirst);
}

Finder _rows() => find.byWidgetPredicate(
  (Widget widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('find-result-row-'),
  skipOffstage: false,
);

Future<void> _pumpList(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    searchHarness(
      FindResultsList(
        results: _shortLogs(),
        words: '',
        today: DateTime(2026, 12, 17),
        sort: FindSort.newestFirst,
        onSort: (FindSort _) {},
        onClearAll: () {},
        onOpenLog: (String _) {},
      ),
    ),
  );
  await _settleFrames(tester);
}

Future<void> _settleFrames(WidgetTester tester) async {
  for (int frame = 0; frame < 6; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets(
    'rows keep arriving when the first thirty fit without scrolling',
    (WidgetTester tester) async {
      await _pumpList(tester, const Size(1254, 4000));
      expect(_rows(), findsNWidgets(_logCount));
      expect(find.text(findEndLine(_logCount)), findsOneWidget);
      expect(find.text(findLoadingLine(FindSort.newestFirst)), findsNothing);
    },
  );

  testWidgets('rows keep arriving when the window grows past the list', (
    WidgetTester tester,
  ) async {
    await _pumpList(tester, const Size(1014, 802));
    expect(_rows(), findsNWidgets(findResultsPageSize));
    tester.view.physicalSize = const Size(1254, 4000);
    await _settleFrames(tester);
    expect(_rows(), findsNWidgets(_logCount));
    expect(find.text(findEndLine(_logCount)), findsOneWidget);
  });
}
