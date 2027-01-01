import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/chooser/capture_chooser_sheet.dart';
import 'package:field_notes/features/capture/chooser/capture_routes_provider.dart';
import 'package:field_notes/features/capture/core/capture_route.dart';
import 'package:field_notes/features/capture/text/text_composer_sheet.dart';
import 'package:field_notes/features/capture/text/text_composer.dart';
import 'package:field_notes/features/day_detail/day_detail.dart';
import 'package:field_notes/features/entry_cards/entry_cards.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/state.dart';

import '../capture/core/capture_test_support.dart' show FakeDraftStore;
import '../../support/composer_room.dart';
import 'support/day_detail_harness.dart';

const Size _phone = Size(384, 832);
const Size _desktop = Size(1280, 900);
const double _statusBar = 34;
const double _gestureBar = 24;
const String _date = '2026-07-19';
const String _dayTitle = 'Sunday, July 19';
const String _note = 'entry-note';
const String _voice = 'entry-voice';

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(
    top: _statusBar,
    bottom: _gestureBar,
  );
  tester.view.viewPadding = const FakeViewPadding(
    top: _statusBar,
    bottom: _gestureBar,
  );
  addTearDown(tester.view.reset);
}

void _useDesktop(WidgetTester tester) {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Entry _entry({
  required String id,
  required int hour,
  EntryType type = EntryType.text,
  String? textContent,
  String? mediaId,
  int? durationMs,
}) {
  return Entry(
    id: id,
    dayId: 'day-1',
    type: type,
    textContent: textContent,
    mediaId: mediaId,
    durationMs: durationMs,
    createdAt: DateTime(2026, 7, 19, hour, 12).millisecondsSinceEpoch,
    updatedAt: 0,
  );
}

List<Entry> _dayEntries() {
  return <Entry>[
    _entry(id: _note, hour: 8, textContent: 'Watered the roses.'),
    _entry(
      id: _voice,
      hour: 18,
      type: EntryType.voice,
      mediaId: 'voice-blob',
      durationMs: 4000,
    ),
  ];
}

class _DayOpener extends StatelessWidget {
  const _DayOpener();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showDayDetail(context, date: _date),
        child: const Text('open day'),
      ),
    );
  }
}

List<Entry> _busyDay() {
  return <Entry>[
    for (int i = 0; i < 12; i++)
      _entry(
        id: 'entry-$i',
        hour: 6 + i,
        textContent: 'A long walk around the pond, number $i, with notes.',
      ),
  ];
}

Future<FakeJournalRepository> _openDay(
  WidgetTester tester, {
  required TargetPlatform platform,
  List<Entry>? entries,
  CaptureRouteRegistry? routes,
}) async {
  final FakeJournalRepository repository = FakeJournalRepository(
    entries: entries ?? _dayEntries(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        journalRepositoryProvider.overrideWithValue(repository),
        draftStoreProvider.overrideWith((Ref ref) => FakeDraftStore()),
        mediaStoreProvider.overrideWith(
          (Ref ref) async => FakeMediaStore(Directory.systemTemp),
        ),
        dayDetailMediaResolverProvider.overrideWith(
          (Ref ref) => FakeMediaResolver(),
        ),
        todayClockProvider.overrideWithValue(() => DateTime(2026, 7, 23, 9)),
        if (routes != null) captureRoutesProvider.overrideWithValue(routes),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: const Scaffold(body: _DayOpener()),
      ),
    ),
  );
  await tester.tap(find.text('open day'));
  await tester.pumpAndSettle();
  return repository;
}

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(PhoneSheet), matching: finder);

Finder _inFooter(Finder finder) =>
    find.descendant(of: find.byKey(phoneSheetFooterKey), matching: finder);

Finder _closeButton() => find
    .ancestor(
      of: _inFooter(find.text('Close')),
      matching: find.byType(Container),
    )
    .first;

void main() {
  testWidgets(
    'a phone day opens as a sheet with Close and Add a log in its footer',
    (WidgetTester tester) async {
      _usePhone(tester);
      final SemanticsHandle semantics = tester.ensureSemantics();
      await _openDay(tester, platform: TargetPlatform.android);

      expect(find.byType(PhoneSheet), findsOneWidget);
      expect(find.byKey(phoneSheetGrabberKey), findsOneWidget);
      expect(
        tester.widget<PhoneSheet>(find.byType(PhoneSheet)).color!.toARGB32(),
        FieldNotesColors.light.panelTop.toARGB32(),
      );
      expect(_inSheet(find.text('a day in the garden')), findsOneWidget);
      final Text title = tester.widget<Text>(_inSheet(find.text(_dayTitle)));
      expect(title.style!.fontSize, 22);
      expect(title.maxLines, isNull);
      expect(title.overflow, isNull);
      expect(find.byKey(dayDetailBackKey), findsNothing);
      expect(_inSheet(find.text(dayDetailMoodPrompt)), findsOneWidget);
      expect(_inSheet(find.text('2 logs that day')), findsOneWidget);
      expect(find.byType(CompactLogCard), findsNWidgets(2));

      expect(find.text('Add a log'), findsOneWidget);
      expect(_inFooter(find.text('Add a log')), findsOneWidget);
      expect(_inFooter(find.text('Close')), findsOneWidget);
      final Rect close = tester.getRect(_closeButton());
      final Rect add = tester.getRect(
        _inFooter(find.byKey(dayDetailAddLogKey)),
      );
      expect(close.height, 48);
      expect(add.height, 48);
      expect(add.left, close.right + phoneSheetActionGap);
      expect(add.right, _phone.width - phoneSheetFooterPadding.right);
      expect(close.left, phoneSheetFooterPadding.left);

      for (final String entryId in <String>[_note, _voice]) {
        for (final Key key in <Key>[logActionsOpenKey, logActionsMoreKey]) {
          final Finder action = find.descendant(
            of: find.byKey(ValueKey<String>(entryId)),
            matching: find.byKey(key),
          );
          expect(action, findsOneWidget, reason: '$entryId $key');
          final Size reach = tester.getSize(action);
          expect(reach.width, greaterThanOrEqualTo(48), reason: entryId);
          expect(reach.height, greaterThanOrEqualTo(48), reason: entryId);
        }
      }
      semantics.dispose();
    },
  );

  testWidgets('a note card More offers Edit note, which opens its editor', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _openDay(tester, platform: TargetPlatform.android);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>(_note)),
        matching: find.byKey(logActionsMoreKey),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(logActionsEditLabel));
    await tester.pumpAndSettle();

    expect(composerTitled('Editing morning note'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Add a log in the footer offers every kind of log for that day', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    final List<(EntryType, String)> opened = <(EntryType, String)>[];
    CaptureRoute recorded(EntryType type) => CaptureRoute(
      type: type,
      open: (BuildContext context, String date) async {
        opened.add((type, date));
        return null;
      },
    );
    await _openDay(
      tester,
      platform: TargetPlatform.android,
      routes: CaptureRouteRegistry.empty
          .withRoute(textCaptureRoute)
          .withRoute(recorded(EntryType.voice))
          .withRoute(recorded(EntryType.video)),
    );

    for (final EntryType type in <EntryType>[
      EntryType.voice,
      EntryType.video,
    ]) {
      await tester.tap(_inFooter(find.byKey(dayDetailAddLogKey)));
      await tester.pumpAndSettle();
      for (final EntryType offered in EntryType.values) {
        expect(find.byKey(captureChooserRowKey(offered)), findsOneWidget);
      }
      await tester.tap(find.byKey(captureChooserRowKey(type)));
      await tester.pumpAndSettle();
      expect(opened.last, (type, _date));
      expect(_inSheet(find.text('2 logs that day')), findsOneWidget);
    }

    await tester.tap(_inFooter(find.byKey(dayDetailAddLogKey)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(captureChooserRowKey(EntryType.text)));
    await tester.pumpAndSettle();

    expect(composerTitled(newNoteTitle), findsOneWidget);
    expect(
      tester.widget<TextComposerSheet>(find.byType(TextComposerSheet)).kicker,
      contains(_dayTitle),
    );
    expect(
      tester.widget<TextComposerSheet>(find.byType(TextComposerSheet)).exit,
      ComposerExit.back,
    );
    expect(_inSheet(find.text('2 logs that day')), findsNothing);

    await tester.tap(find.byKey(composerCloseKey));
    await tester.pumpAndSettle();

    expect(composerTitled(newNoteTitle), findsNothing);
    expect(_inSheet(find.text('2 logs that day')), findsOneWidget);
  });

  for (final (String device, TargetPlatform platform)
      in <(String, TargetPlatform)>[
        ('phone', TargetPlatform.android),
        ('desktop', TargetPlatform.macOS),
      ]) {
    testWidgets(
      'on a $device the day stays in view under New log until a room opens',
      (WidgetTester tester) async {
        final bool phone = platform == TargetPlatform.android;
        phone ? _usePhone(tester) : _useDesktop(tester);
        await _openDay(tester, platform: platform);
        final Finder addLog = phone
            ? _inFooter(find.byKey(dayDetailAddLogKey))
            : find.byKey(dayDetailAddLogKey);

        await tester.tap(addLog);
        await tester.pumpAndSettle();

        expect(
          find.byKey(captureChooserRowKey(EntryType.text)),
          findsOneWidget,
        );
        expect(find.text(_dayTitle), findsOneWidget);
        expect(find.text('2 logs that day'), findsOneWidget);

        await tester.tap(find.byKey(captureChooserRowKey(EntryType.text)));
        await tester.pumpAndSettle();

        expect(composerTitled(newNoteTitle), findsOneWidget);
        expect(find.text('2 logs that day'), findsNothing);
      },
    );
  }

  testWidgets('Close in the footer and a scrim tap both close the day sheet', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    await _openDay(tester, platform: TargetPlatform.android);

    await tester.tap(_closeButton());
    await tester.pumpAndSettle();

    expect(find.byType(PhoneSheet), findsNothing);
    expect(find.byType(DayDetailPanel), findsNothing);

    await tester.tap(find.text('open day'));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneSheet), findsOneWidget);

    await tester.tapAt(Offset(_phone.width / 2, _statusBar + 4));
    await tester.pumpAndSettle();

    expect(find.byType(PhoneSheet), findsNothing);
  });

  testWidgets('a long day scrolls under a fixed header and footer', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    final FakeJournalRepository repository = FakeJournalRepository(
      entries: <Entry>[
        for (int i = 0; i < 12; i++)
          _entry(
            id: 'entry-$i',
            hour: 6 + i,
            textContent: 'A long walk around the pond, number $i, with notes.',
          ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          journalRepositoryProvider.overrideWithValue(repository),
          dayDetailMediaResolverProvider.overrideWith(
            (Ref ref) => FakeMediaResolver(),
          ),
          todayClockProvider.overrideWithValue(() => DateTime(2026, 7, 23, 9)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: fieldNotesTheme(platform: TargetPlatform.android),
          home: const Scaffold(body: _DayOpener()),
        ),
      ),
    );
    await tester.tap(find.text('open day'));
    await tester.pumpAndSettle();

    final Rect sheet = tester.getRect(find.byType(PhoneSheet));
    expect(
      sheet.top,
      greaterThanOrEqualTo(_statusBar + phoneSheetTopClearance),
    );
    final double titleTop = tester
        .getTopLeft(_inSheet(find.text(_dayTitle)))
        .dy;
    final Rect footer = tester.getRect(find.byKey(phoneSheetFooterKey));
    expect(footer.bottom, _phone.height - _gestureBar);

    await tester.drag(find.byType(CompactLogCard).first, const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(_inSheet(find.text(_dayTitle))).dy, titleTop);
    expect(tester.getRect(find.byKey(phoneSheetFooterKey)), footer);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a quiet day gives a short sheet and a busy day grows to near full',
    (WidgetTester tester) async {
      _usePhone(tester);
      await _openDay(
        tester,
        platform: TargetPlatform.android,
        entries: <Entry>[
          _entry(id: _note, hour: 8, textContent: 'Watered the roses.'),
        ],
      );

      expect(find.byType(CompactLogCard), findsOneWidget);
      final Rect quiet = tester.getRect(find.byType(PhoneSheet));
      expect(quiet.height, lessThan(_phone.height * 0.6));
      expect(quiet.bottom, _phone.height);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await _openDay(
        tester,
        platform: TargetPlatform.android,
        entries: _busyDay(),
      );

      final Rect busy = tester.getRect(find.byType(PhoneSheet));
      expect(busy.height, _phone.height - _statusBar - 8);
      expect(busy.top, _statusBar + 8);
      expect(busy.bottom, _phone.height);

      final Finder firstCard = find.byType(CompactLogCard).first;
      final double cardTop = tester.getTopLeft(firstCard).dy;
      await tester.drag(firstCard, const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(tester.getTopLeft(firstCard).dy, lessThan(cardTop - 100));
      expect(tester.getRect(find.byType(PhoneSheet)), busy);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('on macOS a day keeps its centred panel', (
    WidgetTester tester,
  ) async {
    _useDesktop(tester);
    await _openDay(tester, platform: TargetPlatform.macOS);

    expect(find.byType(PhoneSheet), findsNothing);
    expect(find.byType(DayDetailHeader), findsOneWidget);
    expect(find.byKey(dayDetailBackKey), findsOneWidget);
    expect(find.byType(DayDetailEntriesBar), findsOneWidget);
    expect(tester.getSize(find.byKey(dayDetailPanelKey)).width, 1060);
    expect(
      tester.getCenter(find.byKey(dayDetailPanelKey)).dx,
      _desktop.width / 2,
    );
  });
}
