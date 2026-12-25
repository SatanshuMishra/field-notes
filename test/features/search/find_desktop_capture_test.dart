import 'dart:io';
import 'dart:ui' as ui;

import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_desktop_page.dart';
import 'package:field_notes/features/search/find_phone_page.dart';
import 'package:field_notes/features/search/find_pick_chip.dart';
import 'package:field_notes/features/search/find_results_list.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart';
import 'support/find_sample_journal.dart';

const Size _window = Size(1200, 802);
const double _pixelRatio = 2;
const String _captureFolder = 'build/find_captures';

final GlobalKey _captureKey = GlobalKey();
final Finder _showButton = find.byKey(findShowButtonKey);

Future<void> _pumpDesk(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
}) async {
  final FindSampleJournal journal = findSampleJournal();
  tester.view.physicalSize = _window * _pixelRatio;
  tester.view.devicePixelRatio = _pixelRatio;
  tester.view.padding = FakeViewPadding.zero;
  tester.view.viewPadding = FakeViewPadding.zero;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _captureKey,
      child: ProviderScope(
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
          todayClockProvider.overrideWithValue(() => DateTime(2026, 12, 17, 9)),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: fieldNotesTheme(
            platform: TargetPlatform.macOS,
            brightness: brightness,
          ),
          home: const AppShell(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey<String>('rail-search')));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 6; frame++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Finder _chip(String label) => find.byWidgetPredicate(
  (Widget widget) => widget is PickChip && widget.label == label,
  description: 'the $label chip',
);

Future<void> _tapChip(WidgetTester tester, String label) async {
  final Finder chip = _chip(label).last;
  await tester.ensureVisible(chip);
  await _settle(tester);
  await tester.tap(chip);
  await _settle(tester);
}

Future<void> _applied(
  WidgetTester tester,
  List<String> labels, {
  String words = '',
  Brightness brightness = Brightness.dark,
}) async {
  await _pumpDesk(tester, brightness: brightness);
  for (final String label in labels) {
    await _tapChip(tester, label);
  }
  if (words.isNotEmpty) {
    await tester.enterText(find.byKey(findFieldKey), words);
    await _settle(tester);
  }
  await tester.tap(_showButton);
  await _settle(tester);
}

Future<void> _capture(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary =
      _captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final File target = File('$_captureFolder/$name.png');
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _pixelRatio);
    try {
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
  expect(target.lengthSync(), greaterThan(0));
}

Future<void> _loadMaterialIcons() async {
  final String? flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot == null || flutterRoot.isEmpty) {
    throw StateError('FLUTTER_ROOT is not set, so the icon font cannot load');
  }
  final File font = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  final FontLoader loader = FontLoader('MaterialIcons')
    ..addFont(
      font.readAsBytes().then((Uint8List bytes) => ByteData.view(bytes.buffer)),
    );
  await loader.load();
}

void main() {
  setUpAll(_loadMaterialIcons);

  final TargetPlatformVariant macOS = TargetPlatformVariant.only(
    TargetPlatform.macOS,
  );

  testWidgets('desktop opening capture', (WidgetTester tester) async {
    await _pumpDesk(tester);
    expect(find.byType(FindDesktopPage), findsOneWidget);
    await _capture(tester, 'desktop-opening');
  }, variant: macOS);

  testWidgets('desktop results capture', (WidgetTester tester) async {
    await _applied(tester, <String>['Calm', 'Happy'], words: 'lake');
    expect(find.byType(FindResultsList), findsOneWidget);
    await _capture(tester, 'desktop-results');
  }, variant: macOS);

  testWidgets('desktop changing capture', (WidgetTester tester) async {
    await _applied(tester, <String>['Calm', 'Happy'], words: 'lake');
    await tester.tap(find.byKey(findPillKey));
    await _settle(tester);
    expect(find.byKey(findCardKey), findsOneWidget);
    await _tapChip(tester, 'Grateful');
    await _capture(tester, 'desktop-changing');
  }, variant: macOS);

  testWidgets('desktop results light capture', (WidgetTester tester) async {
    await _applied(tester, <String>['Video'], brightness: Brightness.light);
    expect(find.byType(FindResultsList), findsOneWidget);
    await _capture(tester, 'desktop-results-light');
  }, variant: macOS);

  testWidgets('desktop nothing matches capture', (WidgetTester tester) async {
    await _pumpDesk(tester);
    await _tapChip(tester, 'Angry');
    await tester.enterText(find.byKey(findFieldKey), 'snow');
    await _settle(tester);
    expect(tester.widget<StickerButton>(_showButton).label, 'Nothing matches');
    await _capture(tester, 'desktop-nothing');
  }, variant: macOS);
}
