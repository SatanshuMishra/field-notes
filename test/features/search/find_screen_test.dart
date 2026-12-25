import 'dart:async';

import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/day_detail/day_detail.dart';
import 'package:field_notes/features/entry_cards/entry_cards.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_pick_chip.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/search/search_screen.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/find_sample_journal.dart';
import 'support/search_harness.dart';

const String _tappedLog = 'l7';
const String _tappedDate = '2026-12-12';

final TargetPlatformVariant _phoneAndDesktop = TargetPlatformVariant(
  <TargetPlatform>{TargetPlatform.android, TargetPlatform.macOS},
);

class _MissingMedia implements MediaResolver {
  const _MissingMedia();

  @override
  ResolvedMedia? resolved(String? mediaId) => null;

  @override
  Future<ResolvedMedia> resolve(String? mediaId) async =>
      const ResolvedMedia.missing();
}

List<Override> _journalOverrides(FindSampleJournal journal) {
  Day? dayOn(String date) {
    for (final Day day in journal.days) {
      if (day.date == date) {
        return day;
      }
    }
    return null;
  }

  return <Override>[
    allDaysProvider.overrideWith(
      (Ref ref) => Stream<List<Day>>.value(journal.days),
    ),
    searchAllEntriesProvider.overrideWith(
      (Ref ref) => Stream<List<Entry>>.value(journal.entries),
    ),
    todayClockProvider.overrideWithValue(() => DateTime(2026, 12, 17, 9)),
    dayForDateProvider.overrideWith(
      (Ref ref, String date) => Stream<Day?>.value(dayOn(date)),
    ),
    entriesForDateProvider.overrideWith(
      (Ref ref, String date) => Stream<List<Entry>>.value(<Entry>[
        for (final Entry entry in journal.entries)
          if (entry.dayId == dayOn(date)?.id) entry,
      ]),
    ),
    photosForEntryProvider.overrideWith(
      (Ref ref, String entryId) =>
          Stream<List<EntryPhoto>>.value(const <EntryPhoto>[]),
    ),
    dayDetailMediaResolverProvider.overrideWith(
      (Ref ref) async => const _MissingMedia(),
    ),
  ];
}

Future<void> _openTappedLog(WidgetTester tester, Size surface) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    searchHarness(
      const SearchScreen(),
      overrides: _journalOverrides(findSampleJournal()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Voice'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(findShowButtonKey));
  await tester.pumpAndSettle();

  final Finder row = find.byKey(findResultRowKey(_tappedLog));
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

void _expectDayAtTappedLog(WidgetTester tester) {
  final DayDetailPanel panel = tester.widget<DayDetailPanel>(
    find.byType(DayDetailPanel),
  );
  expect(panel.date, _tappedDate);
  expect(panel.focusEntryId, _tappedLog);

  final Finder card = find.byWidgetPredicate(
    (Widget widget) =>
        widget is CompactLogCard && widget.entry.id == _tappedLog,
  );
  expect(card, findsOneWidget);
  final Finder list = find
      .ancestor(of: card, matching: find.byType(Scrollable))
      .first;
  final Rect viewport = tester.getRect(list);
  final Rect shown = tester.getRect(card);
  expect(shown.top, greaterThanOrEqualTo(viewport.top - 0.5));
  expect(shown.top, lessThan(viewport.bottom));

  final Finder highlights = find.descendant(
    of: list,
    matching: find.ancestor(
      of: card,
      matching: find.byWidgetPredicate(
        (Widget widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            ((widget.decoration as BoxDecoration).border != null ||
                (widget.decoration as BoxDecoration).color != null),
      ),
    ),
  );
  expect(highlights, findsNothing);
}

void main() {
  group('opening the day at the tapped log', () {
    testWidgets('on a phone the day opens at the tapped log', (
      WidgetTester tester,
    ) async {
      await _openTappedLog(tester, const Size(384, 832));
      _expectDayAtTappedLog(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('on a computer the day opens at the tapped log', (
      WidgetTester tester,
    ) async {
      await _openTappedLog(tester, const Size(1014, 802));
      _expectDayAtTappedLog(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  group('loading, failed and empty journal', () {
    testWidgets('loading shows the loading line', (WidgetTester tester) async {
      final StreamController<List<Day>> days = StreamController<List<Day>>();
      addTearDown(days.close);
      await tester.pumpWidget(
        searchHarness(
          const SearchScreen(),
          overrides: <Override>[
            allDaysProvider.overrideWith((Ref ref) => days.stream),
            searchAllEntriesProvider.overrideWith(
              (Ref ref) => Stream<List<Entry>>.value(const <Entry>[]),
            ),
          ],
        ),
      );
      await tester.pump();

      expect(
        find.widgetWithText(StateBlock, findLoadingMessage),
        findsOneWidget,
      );
      expect(find.byType(PickChip), findsNothing);
    }, variant: _phoneAndDesktop);

    testWidgets('a failed load offers to try again', (
      WidgetTester tester,
    ) async {
      final FindSampleJournal journal = findSampleJournal();
      for (final bool daysFail in <bool>[true, false]) {
        int dayLoads = 0;
        int logLoads = 0;
        bool healed = false;
        await tester.pumpWidget(
          searchHarness(
            const SearchScreen(),
            overrides: <Override>[
              allDaysProvider.overrideWith((Ref ref) {
                dayLoads++;
                return daysFail && !healed
                    ? Stream<List<Day>>.error(StateError('days unreadable'))
                    : Stream<List<Day>>.value(journal.days);
              }),
              searchAllEntriesProvider.overrideWith((Ref ref) {
                logLoads++;
                return !daysFail && !healed
                    ? Stream<List<Entry>>.error(StateError('logs unreadable'))
                    : Stream<List<Entry>>.value(journal.entries);
              }),
            ],
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(
          find.widgetWithText(StateBlock, findLoadFailedTitle),
          findsOneWidget,
          reason: daysFail ? 'days failing' : 'logs failing',
        );
        expect(find.text(findLoadFailedMessage), findsOneWidget);
        expect(find.byType(PickChip), findsNothing);

        healed = true;
        final int daysBefore = dayLoads;
        final int logsBefore = logLoads;
        await tester.tap(find.text(stateBlockRetryLabel));
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(dayLoads, daysBefore + 1);
        expect(logLoads, logsBefore + 1);
        expect(find.byType(StateBlock), findsNothing);
        expect(find.byType(PickChip), findsWidgets);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }, variant: _phoneAndDesktop);

    testWidgets('a journal with no logs says so instead of the filters', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        searchHarness(
          const SearchScreen(),
          overrides: <Override>[
            allDaysProvider.overrideWith(
              (Ref ref) => Stream<List<Day>>.value(const <Day>[]),
            ),
            searchAllEntriesProvider.overrideWith(
              (Ref ref) => Stream<List<Entry>>.value(const <Entry>[]),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.widgetWithText(StateBlock, findNoLogsTitle), findsOneWidget);
      expect(find.text(findNoLogsMessage), findsOneWidget);
      expect(find.byType(PickChip), findsNothing);
    }, variant: _phoneAndDesktop);
  });
}
