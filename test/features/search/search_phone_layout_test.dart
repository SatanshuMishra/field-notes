import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/shell/phone_bottom_bar.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_desktop_page.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/search.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart';
import 'support/find_sample_journal.dart';

const Size _phone = Size(384, 832);
const double _statusBar = 34;
const double _gestureBar = 24;
const double _headerBottom = _statusBar + 48;
const double _keyboard = 300;
const double _barGapLimit = 16;

final Finder _title = find.text('Find a day');
final Finder _eyebrow = find.text('search');
final Finder _sharedHeaderTitle = find.ancestor(
  of: _title,
  matching: find.byType(PageHeader),
);
final Finder _showButton = find.byKey(findShowButtonKey);
final Finder _picksBar = find.byKey(findPicksBarKey);
final Finder _tabBar = find.byType(PhoneBottomBar);

Future<void> _pumpPhone(WidgetTester tester) => _pumpShell(
  tester,
  platform: TargetPlatform.android,
  surface: _phone,
  tab: 'tab-search',
  bars: const FakeViewPadding(top: _statusBar, bottom: _gestureBar),
);

Future<void> _pumpShell(
  WidgetTester tester, {
  required TargetPlatform platform,
  required Size surface,
  required String tab,
  FakeViewPadding bars = FakeViewPadding.zero,
}) async {
  final FindSampleJournal journal = findSampleJournal();
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = bars;
  tester.view.viewPadding = bars;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...shellOverrides().where(
          (Override override) => override.origin != searchAllEntriesProvider,
        ),
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(journal.days),
        ),
        searchAllEntriesProvider.overrideWith(
          (Ref ref) => Stream<List<Entry>>.value(journal.entries),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: const AppShell(),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.byKey(ValueKey<String>(tab)));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 4; frame++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void _expectTitleAtTop(WidgetTester tester) {
  final Rect eyebrow = tester.getRect(_eyebrow);
  final Rect title = tester.getRect(_title);
  expect(eyebrow.top, moreOrLessEquals(_headerBottom + 6, epsilon: 0.01));
  expect(title.top, moreOrLessEquals(eyebrow.bottom + 1, epsilon: 0.01));
  expect(_sharedHeaderTitle, findsOneWidget);
}

double _tabBarInsetEdge(WidgetTester tester) {
  final Rect page = tester.getRect(find.byType(FindPhonePage));
  final double inset = MediaQuery.paddingOf(
    tester.element(find.byType(FindPhonePage)),
  ).bottom;
  final double edge = page.bottom - inset;
  expect(edge, lessThanOrEqualTo(tester.getRect(_tabBar).top));
  return edge;
}

void _expectJustAbove(Rect upper, double edge) {
  expect(upper.bottom, lessThanOrEqualTo(edge));
  expect(edge - upper.bottom, lessThanOrEqualTo(_barGapLimit));
}

void main() {
  testWidgets(
    'the phone filters sit just above the tab bar inset under the shell title',
    (WidgetTester tester) async {
      await _pumpPhone(tester);

      _expectTitleAtTop(tester);
      _expectJustAbove(tester.getRect(_showButton), _tabBarInsetEdge(tester));
      expect(find.byType(FindResultsList), findsNothing);
    },
  );

  testWidgets('with the keyboard open the filters ride above the keyboard', (
    WidgetTester tester,
  ) async {
    await _pumpPhone(tester);

    tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard);
    await _settle(tester);

    _expectJustAbove(tester.getRect(_showButton), _phone.height - _keyboard);
  });

  testWidgets(
    'show lists the results under the shell title with the picks bar above the tab bar inset',
    (WidgetTester tester) async {
      await _pumpPhone(tester);

      await tester.tap(find.text('Voice'));
      await _settle(tester);
      await tester.tap(_showButton);
      await _settle(tester);

      _expectTitleAtTop(tester);
      expect(find.byType(FindResultsList), findsOneWidget);
      expect(find.textContaining('6 logs on'), findsOneWidget);
      _expectJustAbove(tester.getRect(_picksBar), _tabBarInsetEdge(tester));
      expect(
        tester.getRect(find.byType(FindResultsList)).top,
        greaterThanOrEqualTo(tester.getRect(_title).bottom),
      );
    },
  );

  testWidgets('macOS keeps the filters at the top under the shared title', (
    WidgetTester tester,
  ) async {
    await _pumpShell(
      tester,
      platform: TargetPlatform.macOS,
      surface: const Size(1200, 900),
      tab: 'rail-search',
    );

    expect(find.byType(FindDesktopPage), findsOneWidget);
    expect(_sharedHeaderTitle, findsOneWidget);
    final Rect screen = tester.getRect(find.byType(SearchScreen));
    final Rect field = tester.getRect(find.byType(FindWordsField));
    final Rect show = tester.getRect(_showButton);
    expect(tester.getRect(_eyebrow).top, greaterThan(screen.top));
    expect(field.top, greaterThan(tester.getRect(_title).bottom));
    expect(field.center.dy, moreOrLessEquals(show.center.dy, epsilon: 1));
    expect(show.right, lessThanOrEqualTo(screen.right));
    expect(find.byType(FindResultsList), findsNothing);
  });
}
