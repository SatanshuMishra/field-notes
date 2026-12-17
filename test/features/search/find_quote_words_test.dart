import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_filter.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_picks_summary.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/search_harness.dart';

final Day _calm = dayOf('2026-12-12', mood: Mood.calm);

final List<Entry> _entries = <Entry>[
  entryOf(dayId: _calm.id, id: 'lake', textContent: 'Walked by the lake'),
  entryOf(dayId: _calm.id, id: 'list', textContent: 'Milk and bread'),
];

FindResults _found(String words) => findResults(
  <Day>[_calm],
  _entries,
  FindPicks(words: words),
  FindSort.newestFirst,
);

void main() {
  for (final String quotesOnly in <String>['"', '""', ' " " ', '“”', '„']) {
    test('text made only of quote marks ($quotesOnly) is not a pick', () {
      final FindPicks picks = FindPicks(words: quotesOnly);
      expect(picks.hasWords, isFalse);
      expect(picks.isEmpty, isTrue);
      expect(picks.count, 0);
      expect(findShowLabel(picks, _found(quotesOnly)), 'Show logs');
      expect(findCanShow(picks, _found(quotesOnly)), isFalse);
    });
  }

  test('shown words leave out the quote marks', () {
    final FindPicks picks = FindPicks(words: ' "lake  walk" ');
    expect(findPickNames(picks), <String>['lake walk']);
    expect(findQuotedWords(picks.words), '“lake walk”');
  });

  test('curly double quote marks are ignored like straight ones', () {
    List<String> ids(String words) => <String>[
      for (final FindLog log in _found(words).logs) log.entry.id,
    ];
    expect(ids('“lake”'), <String>['lake']);
    expect(ids('"lake"'), <String>['lake']);
  });
}
