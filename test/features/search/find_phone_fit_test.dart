import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_pick_chip.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/find_sample_journal.dart';

const Size _phone = Size(384, 832);
const double _statusBar = 34;
const double _tabBarInset = 72;

final Finder _showButton = find.byKey(findShowButtonKey);
final Finder _sheet = find.byKey(findSheetKey);

Future<void> _pumpPhone(
  WidgetTester tester, {
  double keyboard = 0,
  double textScale = 1,
}) async {
  final FindSampleJournal sample = findSampleJournal();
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
        builder: (BuildContext context, Widget? app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: const EdgeInsets.only(
              top: _statusBar,
              bottom: _tabBarInset,
            ),
            viewInsets: EdgeInsets.only(bottom: keyboard),
            textScaler: TextScaler.linear(textScale),
          ),
          child: app!,
        ),
        home: const Scaffold(
          resizeToAvoidBottomInset: false,
          body: FindPhonePage(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _chip(String label, {Finder? within}) {
  final Finder chip = find.byWidgetPredicate(
    (Widget widget) => widget is PickChip && widget.label == label,
  );
  return within == null ? chip : find.descendant(of: within, matching: chip);
}

Future<void> _tapChip(WidgetTester tester, String label) async {
  await tester.ensureVisible(_chip(label));
  await tester.pumpAndSettle();
  await tester.tap(_chip(label));
  await tester.pumpAndSettle();
}

Future<void> _typeWords(WidgetTester tester, String words) async {
  await tester.enterText(find.byKey(findFieldKey), words);
  await tester.pumpAndSettle();
}

void _expectShowAboveKeyboard(WidgetTester tester, double keyboard) {
  expect(tester.takeException(), isNull);
  expect(
    tester.getRect(_showButton).bottom,
    lessThanOrEqualTo(_phone.height - keyboard),
  );
}

Future<void> _applied(
  WidgetTester tester,
  List<String> labels, {
  double keyboard = 0,
  double textScale = 1,
}) async {
  await _pumpPhone(tester, keyboard: keyboard, textScale: textScale);
  for (final String label in labels) {
    await _tapChip(tester, label);
  }
  await tester.tap(_showButton);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'the filters stay above the keyboard with the nothing matches line',
    (WidgetTester tester) async {
      await _pumpPhone(tester, keyboard: 300);
      for (final String label in <String>['Notes', 'Voice', 'Calm']) {
        await _tapChip(tester, label);
      }
      await _typeWords(tester, 'zzqx');
      expect(find.text('Nothing matches'), findsOneWidget);
      _expectShowAboveKeyboard(tester, 300);
    },
  );

  for (final double keyboard in <double>[300, 330]) {
    testWidgets(
      'a typo keeps Show above a $keyboard point keyboard at large text',
      (WidgetTester tester) async {
        await _pumpPhone(tester, keyboard: keyboard, textScale: 1.3);
        await _typeWords(tester, 'zzqx');
        _expectShowAboveKeyboard(tester, keyboard);
      },
    );
  }

  testWidgets('the sheet keeps Show above the keyboard at large text', (
    WidgetTester tester,
  ) async {
    await _applied(
      tester,
      <String>['Voice', 'Calm'],
      keyboard: 300,
      textScale: 1.3,
    );
    await tester.tap(find.byKey(findPicksBarKey));
    await tester.pumpAndSettle();
    expect(_sheet, findsOneWidget);
    await _typeWords(tester, 'zzqx');
    _expectShowAboveKeyboard(tester, 300);
    expect(tester.getRect(_sheet).top, greaterThanOrEqualTo(_statusBar));
  });

  testWidgets('the sheet opens with the first picked mood in view', (
    WidgetTester tester,
  ) async {
    await _applied(tester, <String>['Voice', 'Calm']);
    await tester.tap(find.byKey(findPicksBarKey));
    await tester.pumpAndSettle();
    final Finder moods = find.descendant(
      of: _sheet,
      matching: find.byKey(findMoodsRowKey),
    );
    final Rect row = tester.getRect(moods);
    final Rect calm = tester.getRect(_chip('Calm', within: moods));
    expect(calm.left, greaterThanOrEqualTo(row.left));
    expect(calm.right, lessThanOrEqualTo(row.right));
    expect(
      tester.getRect(_chip('Happy', within: moods)).right,
      lessThanOrEqualTo(row.left),
    );
  });

  testWidgets('the sheet dims the page behind it in the dark theme', (
    WidgetTester tester,
  ) async {
    await _applied(tester, <String>['Voice']);
    final FieldNotesColors colors = FieldNotesColors.of(
      tester.element(find.byType(FindPhonePage)),
    );
    await tester.tap(find.byKey(findPicksBarKey));
    await tester.pumpAndSettle();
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

  testWidgets('the count line scrolls away with the results', (
    WidgetTester tester,
  ) async {
    await _applied(tester, <String>['Notes']);
    final Finder count = find.textContaining(' logs on ');
    final double before = tester.getRect(count).top;
    await tester.drag(find.byKey(findResultsScrollKey), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.getRect(count).top, lessThan(before - 150));
  });
}
