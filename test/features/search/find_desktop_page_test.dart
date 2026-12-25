import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_desktop_page.dart';
import 'package:field_notes/features/search/find_filter.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_pick_chip.dart';
import 'package:field_notes/features/search/find_picks_summary.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/find_zero_line.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/find_sample_journal.dart';
import 'support/search_harness.dart';

const Size _pageArea = Size(1014, 802);

final TargetPlatformVariant _macOS = TargetPlatformVariant.only(
  TargetPlatform.macOS,
);

final Finder _showButton = find.byKey(findShowButtonKey);
final Finder _title = find.text(findTitle);
final Finder _pill = find.byKey(findPillKey);
final Finder _card = find.byKey(findCardKey);
final Finder _field = find.byKey(findFieldKey);

Future<void> _pumpDesk(WidgetTester tester) async {
  final FindSampleJournal journal = findSampleJournal();
  tester.view.physicalSize = _pageArea;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    searchHarness(
      const FindDesktopPage(),
      overrides: [
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(journal.days),
        ),
        searchAllEntriesProvider.overrideWith(
          (Ref ref) => Stream<List<Entry>>.value(journal.entries),
        ),
        todayClockProvider.overrideWithValue(() => DateTime(2026, 12, 17, 9)),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Finder _chip(String label, {Finder? within}) {
  final Finder chip = find.byWidgetPredicate(
    (Widget widget) => widget is PickChip && widget.label == label,
    description: 'the $label chip',
  );
  return within == null ? chip : find.descendant(of: within, matching: chip);
}

Future<void> _tapChip(
  WidgetTester tester,
  String label, {
  Finder? within,
}) async {
  await tester.tap(_chip(label, within: within));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(_field, words);
  await tester.pumpAndSettle();
}

Future<void> _show(WidgetTester tester) async {
  await tester.tap(_showButton);
  await tester.pumpAndSettle();
}

Future<void> _applied(
  WidgetTester tester, {
  List<String> chips = const <String>[],
  String words = '',
}) async {
  await _pumpDesk(tester);
  for (final String label in chips) {
    await _tapChip(tester, label);
  }
  if (words.isNotEmpty) {
    await _type(tester, words);
  }
  await _show(tester);
}

Future<void> _openCard(WidgetTester tester) async {
  await tester.tap(_pill);
  await tester.pumpAndSettle();
  expect(_card, findsOneWidget);
}

String _pillName(WidgetTester tester) => tester
    .getSemantics(
      find.descendant(of: _pill, matching: find.byType(FindPicksSummary)),
    )
    .label;

String _showLabel(WidgetTester tester) =>
    tester.widget<StickerButton>(_showButton).label;

bool _showEnabled(WidgetTester tester) =>
    tester.widget<StickerButton>(_showButton).onPressed != null;

bool _focusInside(WidgetTester tester, Finder area) {
  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) {
    return false;
  }
  final Element root = tester.element(area);
  bool inside = identical(focused, root);
  focused.visitAncestorElements((Element ancestor) {
    if (identical(ancestor, root)) {
      inside = true;
      return false;
    }
    return true;
  });
  return inside;
}

Iterable<Rect> _fillsOf(WidgetTester tester) sync* {
  for (final Element element
      in find
          .descendant(
            of: find.byType(FindDesktopPage),
            matching: find.byWidgetPredicate(
              (Widget widget) =>
                  widget is ColoredBox ||
                  widget is Material ||
                  (widget is DecoratedBox &&
                      widget.decoration is BoxDecoration &&
                      ((widget.decoration as BoxDecoration).color != null ||
                          (widget.decoration as BoxDecoration).gradient !=
                              null)),
            ),
          )
          .evaluate()) {
    final RenderBox box = element.renderObject! as RenderBox;
    yield box.localToGlobal(Offset.zero) & box.size;
  }
}

void _expectNoFillBehind(WidgetTester tester, List<Offset> points) {
  for (final Rect fill in _fillsOf(tester)) {
    for (final Offset point in points) {
      expect(
        fill.contains(point),
        isFalse,
        reason: 'a fill at $fill covers the page at $point',
      );
    }
  }
}

void main() {
  group('desktop opening', () {
    testWidgets(
      'the desktop filters sit at the top with field and show on one row',
      (WidgetTester tester) async {
        await _pumpDesk(tester);

        final Rect title = tester.getRect(_title);
        final Rect field = tester.getRect(find.byType(FindWordsField));
        final Rect show = tester.getRect(_showButton);
        expect(field.center.dy, moreOrLessEquals(show.center.dy, epsilon: 1));
        expect(show.left, greaterThan(field.right));
        expect(field.top, greaterThan(title.bottom));
        final Rect kinds = tester.getRect(find.byKey(findKindsRowKey));
        final Rect moods = tester.getRect(find.byKey(findDesktopMoodsKey));
        expect(kinds.top, greaterThan(field.bottom));
        expect(moods.top, greaterThan(kinds.bottom));
        expect(find.byType(FindResultsList), findsNothing);
        expect(find.byType(FindResultsHeader), findsNothing);
      },
      variant: _macOS,
    );

    testWidgets('all ten moods fit on one line in a 1200 point window', (
      WidgetTester tester,
    ) async {
      await _pumpDesk(tester);

      final List<double> rows = <double>[
        for (final Mood mood in moodOrder)
          tester.getCenter(_chip(mood.label)).dy,
      ];
      expect(rows, hasLength(10));
      for (final double row in rows) {
        expect(row, moreOrLessEquals(rows.first, epsilon: 0.5));
      }
    }, variant: _macOS);

    testWidgets('the desktop page paints no background of its own', (
      WidgetTester tester,
    ) async {
      await _pumpDesk(tester);
      _expectNoFillBehind(tester, <Offset>[
        tester.getCenter(_title),
        const Offset(500, 700),
      ]);

      await _tapChip(tester, 'Voice');
      await _show(tester);
      expect(find.byType(FindResultsList), findsOneWidget);
      _expectNoFillBehind(tester, <Offset>[
        tester.getCenter(_title),
        tester.getCenter(find.byType(FindResultsList)),
        const Offset(500, 700),
      ]);
    }, variant: _macOS);
  });

  group('desktop results and picks pill', () {
    testWidgets(
      'show folds the filters into a pill beside the count and sort',
      (WidgetTester tester) async {
        await _applied(tester, chips: <String>['Calm', 'Happy'], words: 'lake');

        expect(find.byType(FindWordsField), findsNothing);
        expect(find.byType(PickChip), findsNothing);
        final double line = tester.getCenter(_pill).dy;
        for (final Finder part in <Finder>[
          find.textContaining(' logs on '),
          find.text(findClearAllLabel),
          find.text(findSortLabel(FindSort.newestFirst)),
        ]) {
          expect(
            tester.getCenter(part).dy,
            moreOrLessEquals(line, epsilon: 4),
            reason: '$part',
          );
        }
        final Finder rows = find.byWidgetPredicate(
          (Widget widget) =>
              widget.key is ValueKey<String> &&
              (widget.key! as ValueKey<String>).value.startsWith(
                'find-result-row-',
              ),
        );
        expect(rows, findsWidgets);
        expect(
          tester.getRect(rows.first).top,
          greaterThan(tester.getRect(_pill).bottom),
        );
      },
      variant: _macOS,
    );

    testWidgets('enter in the field shows the results', (
      WidgetTester tester,
    ) async {
      await _pumpDesk(tester);
      await _type(tester, 'lake');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.byType(FindResultsList), findsOneWidget);
      expect(find.text(findCountLine(5, 3)), findsOneWidget);
    }, variant: _macOS);

    testWidgets('past four picks the pill shows kinds and moods as drawings', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await _applied(
        tester,
        chips: <String>['Notes', 'Voice', 'Calm', 'Happy', 'Grateful'],
      );

      for (final String label in <String>[
        'Notes',
        'Voice',
        'Calm',
        'Happy',
        'Grateful',
      ]) {
        expect(
          find.descendant(of: _pill, matching: find.text(label)),
          findsNothing,
          reason: label,
        );
        expect(_pillName(tester), contains(label));
      }
      semantics.dispose();
    }, variant: _macOS);

    testWidgets('the desktop field clears and follows the chosen words', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await _applied(tester, words: 'lake');
      await _openCard(tester);

      final Finder clear = find.bySemanticsLabel(findClearSearchName);
      expect(clear, findsOneWidget);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_field).controller!.text, '');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      await _openCard(tester);
      expect(tester.widget<TextField>(_field).controller!.text, 'lake');
      semantics.dispose();
    }, variant: _macOS);
  });

  group('desktop changing the filters', () {
    Future<void> openWithGrateful(WidgetTester tester) async {
      await _applied(tester, chips: <String>['Calm', 'Happy'], words: 'lake');
      await _openCard(tester);
      await _tapChip(tester, 'Grateful', within: _card);
    }

    testWidgets(
      'the pill opens a card over the dimmed results with focus inside',
      (WidgetTester tester) async {
        await _applied(tester, chips: <String>['Calm', 'Happy'], words: 'lake');
        await _openCard(tester);

        expect(find.descendant(of: _card, matching: _field), findsOneWidget);
        expect(
          find.descendant(of: _card, matching: find.byType(PickChip)),
          findsNWidgets(EntryType.values.length + moodOrder.length),
        );
        expect(
          find.descendant(of: _card, matching: _showButton),
          findsOneWidget,
        );
        expect(
          tester.getRect(_card).top,
          greaterThanOrEqualTo(tester.getRect(_pill).top - 0.5),
        );
        final Iterable<ModalBarrier> barriers = tester
            .widgetList<ModalBarrier>(find.byType(ModalBarrier))
            .where((ModalBarrier barrier) => barrier.color != null);
        expect(
          barriers.any((ModalBarrier barrier) => barrier.color!.a > 0),
          isTrue,
        );
        expect(_focusInside(tester, _card), isTrue);
      },
      variant: _macOS,
    );

    testWidgets('escape keeps the old picks and returns focus to the pill', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await openWithGrateful(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(_card, findsNothing);
      final String name = _pillName(tester);
      expect(name, contains('lake'));
      expect(name, contains('Calm'));
      expect(name, contains('Happy'));
      expect(name, isNot(contains('Grateful')));
      expect(_focusInside(tester, _pill), isTrue);
      semantics.dispose();
    }, variant: _macOS);

    testWidgets('clicking outside keeps the old picks', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await openWithGrateful(tester);

      final Rect card = tester.getRect(_card);
      await tester.tapAt(Offset(card.center.dx, card.bottom + 40));
      await tester.pumpAndSettle();

      expect(_card, findsNothing);
      final String name = _pillName(tester);
      expect(name, contains('Calm'));
      expect(name, isNot(contains('Grateful')));
      semantics.dispose();
    }, variant: _macOS);

    testWidgets('show in the card applies the change', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await openWithGrateful(tester);

      await tester.tap(find.descendant(of: _card, matching: _showButton));
      await tester.pumpAndSettle();

      expect(_card, findsNothing);
      final String name = _pillName(tester);
      for (final String part in <String>['lake', 'Calm', 'Happy', 'Grateful']) {
        expect(name, contains(part));
      }
      semantics.dispose();
    }, variant: _macOS);
  });

  group('desktop nothing matches', () {
    testWidgets(
      'desktop picks that find nothing disable show and offer removals',
      (WidgetTester tester) async {
        await _pumpDesk(tester);
        await _tapChip(tester, 'Angry');
        await _type(tester, 'snow');

        expect(_showLabel(tester), 'Nothing matches');
        expect(_showEnabled(tester), isFalse);
        final Finder zero = find.byType(FindZeroLine);
        expect(
          find.descendant(of: zero, matching: find.text('Angry')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: zero, matching: find.text('“snow”')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(findRemovePickKey(const FindPick.mood(Mood.angry))),
        );
        await tester.pumpAndSettle();
        expect(_showLabel(tester), 'Show 2 logs');
        expect(_showEnabled(tester), isTrue);
      },
      variant: _macOS,
    );
  });
}
