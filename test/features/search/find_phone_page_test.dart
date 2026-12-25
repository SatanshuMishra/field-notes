import 'dart:ui' show PointerDeviceKind;

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_filter.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_pick_chip.dart';
import 'package:field_notes/features/search/find_picks_summary.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/find_session.dart';
import 'package:field_notes/features/search/find_zero_line.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/find_sample_journal.dart';

const Size _phone = Size(384, 832);
const double _top = 82;
const double _tabBarInset = 72;

final Finder _showButton = find.byKey(findShowButtonKey);
final Finder _title = find.text('Find a day');
final Finder _sheet = find.byKey(findSheetKey);
final Finder _picksBar = find.byKey(findPicksBarKey);

Future<void> _pumpPhone(
  WidgetTester tester, {
  double keyboard = 0,
  FindSampleJournal? journal,
}) async {
  final FindSampleJournal sample = journal ?? findSampleJournal();
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(sample.days),
        ),
        searchAllEntriesProvider.overrideWith(
          (Ref ref) => Stream<List<Entry>>.value(sample.entries),
        ),
        todayClockProvider.overrideWith(
          (Ref ref) =>
              () => DateTime(2026, 12, 17, 9),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(
          platform: TargetPlatform.android,
          brightness: Brightness.dark,
        ),
        home: Builder(
          builder: (BuildContext context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(top: _top, bottom: _tabBarInset),
              viewInsets: EdgeInsets.only(bottom: keyboard),
            ),
            child: const Scaffold(
              resizeToAvoidBottomInset: false,
              body: FindPhonePage(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _showLabel(WidgetTester tester) =>
    tester.widget<StickerButton>(_showButton).label;

bool _showEnabled(WidgetTester tester) =>
    tester.widget<StickerButton>(_showButton).onPressed != null;

Finder _chip(String label, {Finder? within}) {
  final Finder chip = find.byWidgetPredicate(
    (Widget widget) => widget is PickChip && widget.label == label,
  );
  return within == null ? chip : find.descendant(of: within, matching: chip);
}

Future<void> _tapChip(
  WidgetTester tester,
  String label, {
  Finder? within,
}) async {
  final Finder chip = _chip(label, within: within);
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}

Future<void> _show(WidgetTester tester) async {
  await tester.tap(_showButton);
  await tester.pumpAndSettle();
}

Future<void> _applied(WidgetTester tester, List<String> labels) async {
  await _pumpPhone(tester);
  for (final String label in labels) {
    await _tapChip(tester, label);
  }
  await _show(tester);
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(_picksBar);
  await tester.pumpAndSettle();
  expect(_sheet, findsOneWidget);
}

String _picksBarName(WidgetTester tester) {
  return tester
      .getSemantics(
        find.descendant(of: _picksBar, matching: find.byType(FindPicksSummary)),
      )
      .label;
}

Iterable<Rect> _fillsOf(WidgetTester tester, Finder page) sync* {
  for (final Element element
      in find
          .descendant(
            of: page,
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
  for (final Rect fill in _fillsOf(tester, find.byType(FindPhonePage))) {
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
  late SemanticsHandle semantics;

  group('phone opening and picking', () {
    testWidgets('the filters sit at the bottom above the tab bar', (
      WidgetTester tester,
    ) async {
      await _pumpPhone(tester);

      final Rect show = tester.getRect(_showButton);
      expect(show.bottom, lessThanOrEqualTo(_phone.height - _tabBarInset));
      expect(
        show.bottom,
        greaterThanOrEqualTo(_phone.height - _tabBarInset - 16),
      );
      expect(tester.getRect(_title).top, lessThan(_top + 40));
      expect(find.byType(FindResultsList), findsNothing);
      expect(find.text('9:12 PM · note'), findsNothing);
    });

    testWidgets('the show button counts as you pick', (
      WidgetTester tester,
    ) async {
      await _pumpPhone(tester);
      expect(_showLabel(tester), 'Show logs');
      expect(_showEnabled(tester), isFalse);

      await _tapChip(tester, 'Voice');

      expect(_showLabel(tester), 'Show 6 logs');
      expect(_showEnabled(tester), isTrue);
    });

    testWidgets('the phone page paints no background of its own', (
      WidgetTester tester,
    ) async {
      await _pumpPhone(tester);
      final Offset titleCentre = tester.getCenter(_title);
      final Offset emptyMiddle = Offset(_phone.width / 2, _phone.height / 3);
      _expectNoFillBehind(tester, <Offset>[titleCentre, emptyMiddle]);

      await _tapChip(tester, 'Voice');
      await _show(tester);

      final Rect list = tester.getRect(find.byType(FindResultsList));
      _expectNoFillBehind(tester, <Offset>[
        tester.getCenter(_title),
        Offset(list.right - 4, list.center.dy),
        Offset(list.center.dx, list.bottom - 4),
      ]);
    });

    testWidgets('the moods row scrolls sideways by touch and by mouse', (
      WidgetTester tester,
    ) async {
      await _pumpPhone(tester);
      final ScrollableState row = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(findMoodsRowKey),
          matching: find.byType(Scrollable),
        ),
      );
      expect(row.position.pixels, 0);

      await tester.dragFrom(
        tester.getCenter(_chip('Warm')),
        const Offset(-120, 0),
      );
      await tester.pumpAndSettle();
      final double afterTouch = row.position.pixels;
      expect(afterTouch, greaterThan(0));

      await tester.dragFrom(
        tester.getCenter(find.byKey(findMoodsRowKey)),
        const Offset(80, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(row.position.pixels, lessThan(afterTouch));
      for (final PickChip chip in tester.widgetList<PickChip>(
        find.byType(PickChip),
      )) {
        expect(chip.picked, isFalse, reason: chip.label);
      }
      expect(_showLabel(tester), 'Show logs');
    });
  });

  group('phone typing', () {
    testWidgets('the keyboard search key shows the results', (
      WidgetTester tester,
    ) async {
      await _pumpPhone(tester);

      await tester.enterText(find.byKey(findFieldKey), 'lake');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.byType(FindResultsList), findsOneWidget);
      expect(find.text('5 logs on 3 days'), findsOneWidget);
      expect(find.byKey(findFilterTrayKey), findsNothing);
      expect(find.byType(PickChip), findsNothing);
    });

    testWidgets('the filters stay above the keyboard', (
      WidgetTester tester,
    ) async {
      await _pumpPhone(tester, keyboard: 300);

      expect(tester.getRect(_showButton).bottom, lessThan(_phone.height - 300));
    });

    testWidgets('the phone field clears and follows the chosen words', (
      WidgetTester tester,
    ) async {
      semantics = tester.ensureSemantics();
      await _pumpPhone(tester);
      final Finder field = find.byKey(findFieldKey);

      await tester.enterText(field, 'lake');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(findClearSearchName), findsOneWidget);
      await tester.tap(find.byKey(findClearSearchKey));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(FindPhonePage)),
      );
      expect(container.read(findSessionProvider).chosen.words, isEmpty);

      await tester.enterText(field, 'snow');
      await tester.pumpAndSettle();
      await tester.tap(find.text('clear all'));
      await tester.pumpAndSettle();

      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(container.read(findSessionProvider).chosen.isEmpty, isTrue);
      expect(_showLabel(tester), 'Show logs');
      semantics.dispose();
    });
  });

  group('phone results and picks bar', () {
    testWidgets('show hides the filters and the results fill the page', (
      WidgetTester tester,
    ) async {
      await _applied(tester, <String>['Voice', 'Calm']);

      expect(find.byType(PickChip), findsNothing);
      final Rect title = tester.getRect(_title);
      final Rect list = tester.getRect(find.byType(FindResultsList));
      final Rect bar = tester.getRect(_picksBar);
      expect(list.top, greaterThanOrEqualTo(title.bottom));
      expect(list.top - title.bottom, lessThan(24));
      expect(list.bottom, lessThanOrEqualTo(bar.top));
      expect(bar.top - list.bottom, lessThan(16));
      expect(bar.bottom, lessThanOrEqualTo(_phone.height - _tabBarInset));
    });

    testWidgets('the picks bar opens the filters as a sheet', (
      WidgetTester tester,
    ) async {
      await _applied(tester, <String>['Voice', 'Calm']);

      await _openSheet(tester);

      final Rect sheet = tester.getRect(_sheet);
      expect(sheet.bottom, _phone.height);
      final Color dimming = findDimScrim(
        tester.element(find.byType(FindPhonePage)),
      );
      expect(
        find.byWidgetPredicate(
          (Widget widget) => widget is ModalBarrier && widget.color == dimming,
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _sheet, matching: find.byType(PickChip)),
        findsNWidgets(13),
      );
      expect(
        find.descendant(of: _sheet, matching: find.byKey(findFieldKey)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _sheet, matching: _showButton),
        findsOneWidget,
      );
      expect(
        tester.widget<PickChip>(_chip('Voice', within: _sheet)).picked,
        isTrue,
      );
      expect(
        tester.widget<PickChip>(_chip('Calm', within: _sheet)).picked,
        isTrue,
      );
      expect(
        tester.widget<PickChip>(_chip('Notes', within: _sheet)).picked,
        isFalse,
      );
    });
  });

  group('phone changing the filters', () {
    testWidgets('show in the sheet applies the change', (
      WidgetTester tester,
    ) async {
      semantics = tester.ensureSemantics();
      await _applied(tester, <String>['Voice']);
      await _openSheet(tester);

      await _tapChip(tester, 'Notes', within: _sheet);
      await tester.tap(find.descendant(of: _sheet, matching: _showButton));
      await tester.pumpAndSettle();

      expect(_sheet, findsNothing);
      expect(_picksBarName(tester), 'Change the filters: Notes, Voice');
      semantics.dispose();
    });

    testWidgets('tapping outside or going back keeps the old picks', (
      WidgetTester tester,
    ) async {
      semantics = tester.ensureSemantics();
      await _applied(tester, <String>['Voice']);

      await _openSheet(tester);
      await _tapChip(tester, 'Notes', within: _sheet);
      await tester.tapAt(const Offset(20, 120));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(_picksBarName(tester), 'Change the filters: Voice');

      await _openSheet(tester);
      await _tapChip(tester, 'Notes', within: _sheet);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(_picksBarName(tester), 'Change the filters: Voice');
      semantics.dispose();
    });

    testWidgets('clear all in the sheet empties only the chosen picks', (
      WidgetTester tester,
    ) async {
      semantics = tester.ensureSemantics();
      await _applied(tester, <String>['Voice', 'Calm']);
      await _openSheet(tester);

      await tester.tap(
        find.descendant(of: _sheet, matching: find.text('clear all')),
      );
      await tester.pumpAndSettle();

      expect(_sheet, findsOneWidget);
      for (final PickChip chip in tester.widgetList<PickChip>(
        find.descendant(of: _sheet, matching: find.byType(PickChip)),
      )) {
        expect(chip.picked, isFalse, reason: chip.label);
      }
      expect(
        tester
            .widget<StickerButton>(
              find.descendant(of: _sheet, matching: _showButton),
            )
            .label,
        'Show logs',
      );

      await tester.tapAt(const Offset(20, 120));
      await tester.pumpAndSettle();
      expect(_sheet, findsNothing);
      expect(_picksBarName(tester), 'Change the filters: Voice, Calm');
      semantics.dispose();
    });
  });

  group('phone nothing matches', () {
    testWidgets(
      'phone picks that find nothing disable show and offer removals',
      (WidgetTester tester) async {
        await _pumpPhone(tester);
        await _tapChip(tester, 'Angry');
        await tester.enterText(find.byKey(findFieldKey), 'snow');
        await tester.pumpAndSettle();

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

        await tester.tap(find.byKey(findRemovePickKey(FindPick.words)));
        await tester.pumpAndSettle();

        expect(_showLabel(tester), 'Show 2 logs');
        expect(_showEnabled(tester), isTrue);
        expect(
          tester.widget<TextField>(find.byKey(findFieldKey)).controller!.text,
          isEmpty,
        );
      },
    );
  });
}
