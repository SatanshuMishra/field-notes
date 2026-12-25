import 'package:field_notes/design/flowers/flowers.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_filter.dart';
import 'package:field_notes/features/search/find_pick_chip.dart';
import 'package:field_notes/features/search/find_picks_summary.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/find_zero_line.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/search_harness.dart';

final DateTime _today = DateTime(2026, 12, 17);

Day _day(String date, {Mood? mood}) =>
    Day(id: 'day-$date', date: date, mood: mood, createdAt: 0, updatedAt: 0);

Entry _log(
  String id,
  Day day, {
  EntryType type = EntryType.text,
  String? text,
  String? title,
  int hour = 9,
  int minute = 0,
  int? durationMs,
}) {
  final List<int> parts = day.date.split('-').map(int.parse).toList();
  final int at = DateTime(
    parts[0],
    parts[1],
    parts[2],
    hour,
    minute,
  ).millisecondsSinceEpoch;
  return Entry(
    id: id,
    dayId: day.id,
    type: type,
    textContent: text,
    title: title,
    durationMs: durationMs,
    createdAt: at,
    updatedAt: at,
  );
}

FindResults _results(
  List<Day> days,
  List<Entry> entries, {
  String words = '',
  FindSort sort = FindSort.newestFirst,
}) => findResults(days, entries, FindPicks(words: words), sort);

Widget _list(
  FindResults results, {
  String words = '',
  FindSort sort = FindSort.newestFirst,
  ValueChanged<FindSort>? onSort,
  ValueChanged<String>? onOpenLog,
}) {
  return searchHarness(
    FindResultsList(
      results: results,
      words: words,
      today: _today,
      sort: sort,
      onSort: onSort ?? (FindSort _) {},
      onClearAll: () {},
      onOpenLog: onOpenLog ?? (String _) {},
    ),
  );
}

FindResults _logsOnDays(int logCount, int dayCount) {
  final List<Day> days = <Day>[
    for (int index = 0; index < dayCount; index++)
      _day('2026-11-${(index + 1).toString().padLeft(2, '0')}'),
  ];
  final List<Entry> entries = <Entry>[
    for (int index = 0; index < logCount; index++)
      _log(
        'log-$index',
        days[index % dayCount],
        text: 'Log number $index',
        hour: index ~/ dayCount,
      ),
  ];
  return _results(days, entries);
}

Finder _resultRows() => find.byWidgetPredicate(
  (Widget widget) =>
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('find-result-row-'),
  skipOffstage: false,
);

Future<void> _scrollToEnd(WidgetTester tester) async {
  await tester.drag(find.byKey(findResultsScrollKey), const Offset(0, -50000));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

RichText _richTextReading(WidgetTester tester, String text) =>
    tester.widget<RichText>(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is RichText && widget.text.toPlainText() == text,
      ),
    );

void main() {
  group('PickChip', () {
    testWidgets('tapping a chip reports the toggle', (
      WidgetTester tester,
    ) async {
      int toggles = 0;
      await tester.pumpWidget(
        searchHarness(
          Center(
            child: PickChip.mood(
              Mood.calm,
              picked: false,
              available: true,
              onToggle: () => toggles++,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Calm'));
      await tester.pump();

      expect(toggles, 1);
    });

    testWidgets('a picked chip shows a check badge and keeps its width', (
      WidgetTester tester,
    ) async {
      Widget chip(bool picked) => searchHarness(
        Center(
          child: PickChip.mood(
            Mood.calm,
            picked: picked,
            available: true,
            onToggle: () {},
          ),
        ),
      );

      await tester.pumpWidget(chip(false));
      final Size unpicked = tester.getSize(find.byType(PickChip));
      expect(find.byKey(pickChipBadgeKey), findsNothing);

      await tester.pumpWidget(chip(true));
      final Size picked = tester.getSize(find.byType(PickChip));
      expect(find.byKey(pickChipBadgeKey), findsOneWidget);

      expect(picked.width, unpicked.width);
    });

    testWidgets('a faded chip ignores taps and says why', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      int toggles = 0;
      await tester.pumpWidget(
        searchHarness(
          Center(
            child: PickChip.kind(
              EntryType.video,
              picked: false,
              available: false,
              onToggle: () => toggles++,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Video'), warnIfMissed: false);
      await tester.pump();

      expect(toggles, 0);
      expect(
        tester.getSemantics(find.byType(PickChip)),
        isSemantics(
          label: 'Video, would find nothing',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      semantics.dispose();
    });

    testWidgets('chips are announced with their selected state', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        searchHarness(
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                PickChip.mood(
                  Mood.calm,
                  picked: true,
                  available: true,
                  onToggle: () {},
                ),
                PickChip.mood(
                  Mood.happy,
                  picked: false,
                  available: true,
                  onToggle: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(PickChip).first),
        isSemantics(
          label: 'Calm',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
        ),
      );
      expect(
        tester.getSemantics(find.byType(PickChip).last),
        isSemantics(
          label: 'Happy',
          isButton: true,
          hasSelectedState: true,
          isSelected: false,
        ),
      );
      semantics.dispose();
    });

    testWidgets('phone chips keep a 48 point tap area', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await tester.pumpWidget(
        searchHarness(
          Center(
            child: PickChip.mood(
              Mood.calm,
              picked: false,
              available: true,
              onToggle: () {},
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byKey(pickChipFaceKey)).height, 40);
      expect(
        tester.getSize(find.byType(PickChip)).height,
        greaterThanOrEqualTo(48),
      );
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('FindResultsList', () {
    testWidgets('logs sit under their day with its flower and date', (
      WidgetTester tester,
    ) async {
      final Day happy = _day('2026-12-16', mood: Mood.happy);
      final Day plain = _day('2026-12-05');
      await tester.pumpWidget(
        _list(
          _results(
            <Day>[happy, plain],
            <Entry>[
              _log('a', happy, text: 'Finished the book'),
              _log('b', plain, text: 'Gran laughed'),
            ],
          ),
        ),
      );

      final Finder happyHeading = find.text('Wednesday, December 16');
      final Finder plainHeading = find.text('Saturday, December 5');
      expect(happyHeading, findsOneWidget);
      expect(plainHeading, findsOneWidget);
      final Finder happyFlower = find.byWidgetPredicate(
        (Widget widget) =>
            widget is FlowerBloom && widget.kind == Mood.happy.flower,
      );
      expect(happyFlower, findsOneWidget);
      expect(find.byKey(findEmptyMoodKey), findsOneWidget);
      expect(
        (tester.getCenter(happyFlower).dy - tester.getCenter(happyHeading).dy)
            .abs(),
        lessThan(4),
      );
      expect(
        (tester.getCenter(find.byKey(findEmptyMoodKey)).dy -
                tester.getCenter(plainHeading).dy)
            .abs(),
        lessThan(4),
      );
    });

    testWidgets('each log row shows time kind length and line', (
      WidgetTester tester,
    ) async {
      final Day day = _day('2026-12-05', mood: Mood.love);
      final String long = List<String>.filled(
        40,
        'Gran laughed so hard at the story.',
      ).join(' ');
      await tester.pumpWidget(
        _list(
          _results(
            <Day>[day],
            <Entry>[
              _log(
                'note',
                day,
                text: 'Finished the book tonight',
                hour: 21,
                minute: 12,
              ),
              _log(
                'video',
                day,
                type: EntryType.video,
                title: "Gran's birthday lunch",
                hour: 13,
                minute: 30,
                durationMs: 52000,
              ),
              _log('long', day, text: long, hour: 8),
            ],
          ),
        ),
      );

      final Finder noteStamp = find.text('9:12 PM · note');
      final Finder videoStamp = find.text('1:30 PM · video · 0:52');
      expect(noteStamp, findsOneWidget);
      expect(videoStamp, findsOneWidget);
      final Finder noteLine = find.text('Finished the book tonight');
      final Finder videoLine = find.text("Gran's birthday lunch");
      expect(
        tester.getTopLeft(noteLine).dy,
        greaterThan(tester.getBottomLeft(noteStamp).dy - 1),
      );
      expect(
        tester.getTopLeft(videoLine).dy,
        greaterThan(tester.getBottomLeft(videoStamp).dy - 1),
      );
      final RichText longLine = _richTextReading(tester, long);
      expect(longLine.maxLines, 2);
      expect(longLine.overflow, TextOverflow.ellipsis);
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        find.byWidget(longLine),
      );
      expect(paragraph.didExceedMaxLines, isTrue);
    });

    testWidgets('tapping a log reports that log', (WidgetTester tester) async {
      final Day day = _day('2026-12-12', mood: Mood.calm);
      final List<String> opened = <String>[];
      await tester.pumpWidget(
        _list(
          _results(
            <Day>[day],
            <Entry>[
              _log('l6', day, text: 'Walked down to the lake'),
              _log(
                'l7',
                day,
                type: EntryType.voice,
                title: 'Lake walk',
                hour: 20,
              ),
            ],
          ),
          onOpenLog: opened.add,
        ),
      );

      await tester.tap(find.byKey(findResultRowKey('l7')));
      await tester.pump();

      expect(opened, <String>['l7']);
    });

    testWidgets('the count line counts logs and days', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_list(_logsOnDays(6, 4)));
      expect(find.text('6 logs on 4 days'), findsOneWidget);

      await tester.pumpWidget(_list(_logsOnDays(1, 1)));
      expect(find.text('1 log on 1 day'), findsOneWidget);
    });

    testWidgets('the list ends by saying all were shown', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_list(_logsOnDays(6, 4)));
      await _scrollToEnd(tester);
      expect(find.text('that’s all 6'), findsOneWidget);

      await tester.pumpWidget(_list(_logsOnDays(1, 1)));
      expect(find.text('that’s the only one'), findsOneWidget);
    });

    testWidgets('the sort menu offers newest and oldest first', (
      WidgetTester tester,
    ) async {
      final List<FindSort> chosen = <FindSort>[];
      await tester.pumpWidget(_list(_logsOnDays(2, 1), onSort: chosen.add));

      await tester.tap(find.text('newest first'));
      await tester.pumpAndSettle();
      expect(find.text('Newest first'), findsOneWidget);
      expect(find.text('Oldest first'), findsOneWidget);

      await tester.tap(find.text('Oldest first'));
      await tester.pumpAndSettle();

      expect(chosen, <FindSort>[FindSort.oldestFirst]);
    });

    testWidgets('typed words are highlighted in each line', (
      WidgetTester tester,
    ) async {
      final Day day = _day('2026-12-12', mood: Mood.calm);
      const String line = 'Walked down to the lake after dinner';
      await tester.pumpWidget(
        _list(
          _results(
            <Day>[day],
            <Entry>[_log('l6', day, text: line)],
            words: 'lake',
          ),
          words: 'lake',
        ),
      );

      final InlineSpan text = _richTextReading(tester, line).text;
      final List<TextSpan> spans = <TextSpan>[];
      text.visitChildren((InlineSpan span) {
        if (span is TextSpan && (span.text ?? '').isNotEmpty) {
          spans.add(span);
        }
        return true;
      });
      final List<TextSpan> lit = <TextSpan>[
        for (final TextSpan span in spans)
          if (span.style?.backgroundColor == Palette.highlight) span,
      ];
      expect(lit.map((TextSpan span) => span.text), <String>['lake']);
      expect(
        spans
            .where((TextSpan span) => span.text != 'lake')
            .every((TextSpan span) => span.style?.backgroundColor == null),
        isTrue,
      );
    });

    testWidgets('rows arrive thirty at a time with a loading line', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_list(_logsOnDays(75, 25)));
      await tester.pump();

      expect(_resultRows(), findsNWidgets(30));
      expect(
        find.text('loading older logs', skipOffstage: false),
        findsOneWidget,
      );

      await _scrollToEnd(tester);
      expect(_resultRows(), findsNWidgets(60));
      expect(
        find.text('loading older logs', skipOffstage: false),
        findsOneWidget,
      );

      await _scrollToEnd(tester);
      expect(_resultRows(), findsNWidgets(75));
      expect(
        find.text('loading older logs', skipOffstage: false),
        findsNothing,
      );
      expect(find.text('that’s all 75', skipOffstage: false), findsOneWidget);
    });
  });

  group('FindPicksSummary', () {
    final FindPicks picks = FindPicks(
      kinds: <EntryType>{EntryType.text},
      moods: <Mood>{Mood.calm},
      words: 'lake',
    );

    Widget summary(int crowdLimit, {VoidCallback? onChange}) => searchHarness(
      Center(
        child: SizedBox(
          width: 360,
          child: FindPicksSummary(
            picks: picks,
            crowdLimit: crowdLimit,
            onChange: onChange ?? () {},
          ),
        ),
      ),
    );

    testWidgets('words come first then kinds and moods', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(summary(4));

      final List<double> lefts = <double>[
        for (final String text in <String>['“lake”', 'Notes', 'Calm', 'edit'])
          tester.getTopLeft(find.text(text)).dx,
      ];
      expect(lefts, orderedEquals(List<double>.of(lefts)..sort()));
      expect(lefts.toSet(), hasLength(4));
    });

    testWidgets(
      'past the crowding limit kinds and moods show their drawing only',
      (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        await tester.pumpWidget(summary(2));

        expect(find.text('Notes'), findsNothing);
        expect(find.text('Calm'), findsNothing);
        expect(find.text('“lake”'), findsOneWidget);
        expect(find.byType(FindPickDrawing), findsNWidgets(2));
        expect(
          find.bySemanticsLabel('Change the filters: lake, Notes, Calm'),
          findsOneWidget,
        );
        semantics.dispose();
      },
    );

    testWidgets('tapping the summary asks to change the filters', (
      WidgetTester tester,
    ) async {
      int changes = 0;
      await tester.pumpWidget(summary(4, onChange: () => changes++));

      await tester.tap(find.byType(FindPicksSummary));
      await tester.pump();

      expect(changes, 1);
    });
  });

  group('FindZeroLine', () {
    final FindPicks picks = FindPicks(moods: <Mood>{Mood.angry}, words: 'snow');

    testWidgets('each pick and the words become a removable chip', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        searchHarness(FindZeroLine(picks: picks, onRemove: (FindPick _) {})),
      );

      final Finder line = find.text('nothing matches, try removing one');
      final Finder angry = find.text('Angry');
      final Finder snow = find.text('“snow”');
      expect(line, findsOneWidget);
      expect(angry, findsOneWidget);
      expect(snow, findsOneWidget);
      expect(
        tester.getTopLeft(angry).dy,
        greaterThan(tester.getTopLeft(line).dy),
      );
      expect(
        tester.getTopLeft(snow).dx,
        greaterThan(tester.getTopLeft(angry).dx),
      );
      expect(find.bySemanticsLabel('Remove Angry'), findsOneWidget);
      expect(find.bySemanticsLabel('Remove “snow”'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('removing a chip reports which pick', (
      WidgetTester tester,
    ) async {
      final List<FindPick> removed = <FindPick>[];
      await tester.pumpWidget(
        searchHarness(FindZeroLine(picks: picks, onRemove: removed.add)),
      );

      await tester.tap(find.byKey(findRemovePickKey(FindPick.words)));
      await tester.pump();

      expect(removed, <FindPick>[FindPick.words]);
    });
  });
}
