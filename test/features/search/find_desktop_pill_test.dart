import 'dart:math' as math;

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_desktop_page.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_pick_chip.dart';
import 'package:field_notes/features/search/find_picks_summary.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/find_sample_journal.dart';

const Size _pageArea = Size(1014, 802);
const double _pillToCount = 32;
const double _pickToEdit = 34;

final Finder _pill = find.byKey(findPillKey);
final Finder _countLine = find.textContaining(
  RegExp(r'^\d+ logs? on \d+ days?$'),
);

Future<void> _applied(
  WidgetTester tester, {
  List<String> chips = const <String>[],
  String words = '',
}) async {
  final FindSampleJournal journal = findSampleJournal();
  tester.view.physicalSize = _pageArea;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(journal.days),
        ),
        searchAllEntriesProvider.overrideWith(
          (Ref ref) => Stream<List<Entry>>.value(journal.entries),
        ),
        todayClockProvider.overrideWithValue(() => DateTime(2026, 12, 17, 9)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(
          platform: TargetPlatform.macOS,
          brightness: Brightness.dark,
        ),
        home: const Scaffold(body: FindDesktopPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  for (final String label in chips) {
    await tester.tap(
      find.byWidgetPredicate(
        (Widget widget) => widget is PickChip && widget.label == label,
      ),
    );
    await tester.pumpAndSettle();
  }
  if (words.isNotEmpty) {
    await tester.enterText(find.byKey(findFieldKey), words);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(findShowButtonKey));
  await tester.pumpAndSettle();
}

double _lastPickRight(WidgetTester tester) {
  final Finder picks = find.descendant(
    of: _pill,
    matching: find.byWidgetPredicate(
      (Widget widget) => widget is Text && widget.data != findEditLabel,
    ),
  );
  return <double>[
    for (int index = 0; index < picks.evaluate().length; index++)
      tester.getRect(picks.at(index)).right,
  ].reduce(math.max);
}

void main() {
  for (final ({List<String> chips, String words}) picks
      in <({List<String> chips, String words})>[
        (chips: <String>['Calm', 'Happy'], words: 'lake'),
        (chips: <String>['Video'], words: ''),
      ]) {
    testWidgets(
      'the pill hugs ${picks.chips} and the count line sits beside it',
      (WidgetTester tester) async {
        await _applied(tester, chips: picks.chips, words: picks.words);
        final Rect pill = tester.getRect(_pill);
        final Rect count = tester.getRect(_countLine);
        final Rect edit = tester.getRect(
          find.descendant(of: _pill, matching: find.text(findEditLabel)),
        );
        expect(
          edit.left - _lastPickRight(tester),
          lessThanOrEqualTo(_pickToEdit),
        );
        expect(count.left, greaterThan(pill.right));
        expect(count.left - pill.right, lessThanOrEqualTo(_pillToCount));
      },
    );
  }

  testWidgets('the card dims the page behind it in the dark theme', (
    WidgetTester tester,
  ) async {
    await _applied(tester, chips: <String>['Calm']);
    final FieldNotesColors colors = FieldNotesColors.of(
      tester.element(find.byType(FindDesktopPage)),
    );
    await tester.tap(_pill);
    await tester.pumpAndSettle();
    expect(find.byKey(findCardKey), findsOneWidget);
    final Color scrim = tester
        .widgetList<ModalBarrier>(find.byType(ModalBarrier))
        .last
        .color!;
    for (final Color page in <Color>[
      colors.page,
      colors.pageGradientInner,
      colors.pageGradientOuter,
    ]) {
      expect(
        Color.alphaBlend(scrim, page).computeLuminance(),
        lessThan(page.computeLuminance()),
      );
    }
  });
}
