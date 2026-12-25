import 'dart:async';

import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture_date.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_view_state.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/platform/meadow_picture_out.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/garden_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_full_screen.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/garden_harness.dart';

const Size _phone = Size(384, 832);
const double _gestureBar = 24;
const int _meadowKey = 20260415;
const Key _pageKey = ValueKey<String>('meadow-save-page');
const Duration _frame = Duration(milliseconds: 16);
const int _renderTurns = 3000;

final DateTime _noon = DateTime.utc(2026, 6, 10, 18);
final SkyLocation _edmonton = resolveSkyLocation(
  'America/Edmonton',
  const Duration(hours: -6),
);

final MeadowYear _year = MeadowYear.build(
  days: <Day>[
    for (int day = 1; day <= 20; day++)
      dayOf(
        captureDateKey(DateTime(2026, 4, day)),
        mood: moodOrder[day % moodOrder.length],
      ),
  ],
  entryCounts: <String, int>{captureDateKey(DateTime(2026, 4, 3)): 2},
  year: 2026,
  today: DateTime(2026, 6, 10),
);

class _FakePictureOut implements MeadowPictureOut {
  final List<Uint8List> copies = <Uint8List>[];
  final List<(Uint8List, String)> saves = <(Uint8List, String)>[];
  bool savesFail = false;
  PictureSaveOutcome outcome = PictureSaveOutcome.saved;

  @override
  Future<bool> copyPng(Uint8List png) async {
    copies.add(png);
    return true;
  }

  @override
  Future<PictureSaveOutcome> savePng(Uint8List png, String fileName) async {
    saves.add((png, fileName));
    if (savesFail) {
      throw PlatformException(code: 'unwritable', message: 'disk full');
    }
    return outcome;
  }
}

Size _pngSize(Uint8List png) {
  expect(png.sublist(0, 8), <int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ], reason: 'the bytes are a PNG');
  final ByteData header = ByteData.sublistView(png, 16, 24);
  return Size(header.getUint32(0).toDouble(), header.getUint32(4).toDouble());
}

Future<void> _openFullScreen(WidgetTester tester, _FakePictureOut out) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 34, bottom: _gestureBar);
  tester.view.viewPadding = const FakeViewPadding(top: 34, bottom: _gestureBar);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    gardenHarness(
      const SizedBox.expand(key: _pageKey),
      platform: TargetPlatform.android,
      overrides: <Override>[
        meadowPictureOutProvider.overrideWithValue(out),
        skyClockProvider.overrideWithValue(() => _noon),
        skyLocationProvider.overrideWith((Ref ref) async => _edmonton),
      ],
    ),
  );
  await tester.pump();
  final MeadowFullScreenRequest request = MeadowFullScreenRequest(
    year: 2026,
    hourMinutes: null,
    growthPoint: _year.limit,
  );
  ProviderScope.containerOf(
    tester.element(find.byKey(_pageKey)),
    listen: false,
  ).read(meadowViewStateProvider.notifier).openFullScreen(request);
  unawaited(
    openMeadowFullScreen(
      tester.element(find.byKey(_pageKey)),
      request: request,
      year: _year,
      seed: meadowSeed(_meadowKey, 2026),
      compact: true,
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.pump(meadowFullScreenFade + _frame);
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byKey(meadowFullScreenSaveKey));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _renderUntil(WidgetTester tester, bool Function() done) async {
  for (int turn = 0; turn < _renderTurns && !done(); turn++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(_frame);
  }
  expect(done(), isTrue, reason: 'the picture never reached the port');
  await tester.pump();
  await tester.pump(_frame);
}

Future<void> _finish(WidgetTester tester) async {
  dismissTransientToast();
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('full screen shows only the meadow and three glass circles', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _openFullScreen(tester, _FakePictureOut());

    final List<Rect> circles = <Rect>[
      for (final String name in <String>[
        meadowPlayTheDayLabel,
        'Save a picture',
        'Leave full screen',
      ])
        tester.getRect(find.bySemanticsLabel(name)),
    ];
    final double rowBottom = _phone.height - _gestureBar - 12;
    for (final Rect circle in circles) {
      expect(circle.size, const Size(48, 48));
      expect(circle.bottom, closeTo(rowBottom, 0.5));
    }
    expect(circles[0].right, lessThan(circles[1].left));
    expect(circles[1].right, lessThan(circles[2].left));
    final double rowCentre = (circles.first.left + circles.last.right) / 2;
    expect(rowCentre, closeTo(_phone.width / 2, 0.5));

    expect(find.text('your meadow'), findsNothing);
    expect(find.text('your 2026 meadow'), findsNothing);
    expect(find.text('2026'), findsNothing);
    expect(
      find.textContaining(RegExp(r'\d+ (bloom|day|sprout)')),
      findsNothing,
    );

    semantics.dispose();
    await _finish(tester);
  });

  testWidgets('Save a picture opens Copy image and Save as PNG', (
    WidgetTester tester,
  ) async {
    await _openFullScreen(tester, _FakePictureOut());
    expect(find.text('Copy image'), findsNothing);

    await _openMenu(tester);

    expect(find.text('save a picture'), findsOneWidget);
    expect(find.text('Copy image'), findsOneWidget);
    expect(find.text('Save as PNG'), findsOneWidget);
    expect(find.text('to Pictures'), findsOneWidget);
    expect(
      tester.getRect(find.text('Copy image')).bottom,
      lessThan(tester.getRect(find.byKey(meadowFullScreenSaveKey)).top),
    );

    await _finish(tester);
  });

  testWidgets(
    'Copy image hands the port a 4200 by 1920 PNG of the whole land',
    (WidgetTester tester) async {
      final _FakePictureOut out = _FakePictureOut();
      await _openFullScreen(tester, out);
      await _openMenu(tester);

      await tester.tap(find.text('Copy image'));
      await _renderUntil(tester, () => out.copies.isNotEmpty);

      expect(out.copies, hasLength(1));
      expect(_pngSize(out.copies.single), const Size(4200, 1920));
      expect(out.saves, isEmpty);
      expect(find.text('Picture copied.'), findsOneWidget);
      expect(find.text('Copy image'), findsNothing);

      await _finish(tester);
    },
  );

  testWidgets('Save as PNG hands the port the picture with its file name', (
    WidgetTester tester,
  ) async {
    final _FakePictureOut out = _FakePictureOut();
    await _openFullScreen(tester, out);

    await _openMenu(tester);
    await tester.tap(find.text('Save as PNG'));
    await _renderUntil(tester, () => out.saves.isNotEmpty);

    expect(out.saves, hasLength(1));
    final (Uint8List png, String name) = out.saves.single;
    expect(_pngSize(png), const Size(4200, 1920));
    expect(name, 'Field Notes meadow 2026.png');
    expect(out.copies, isEmpty);
    expect(find.text('Picture saved.'), findsOneWidget);

    out.savesFail = true;
    await _openMenu(tester);
    await tester.tap(find.text('Save as PNG'));
    await _renderUntil(tester, () => out.saves.length == 2);

    expect(out.saves.last.$2, 'Field Notes meadow 2026.png');
    expect(find.text("Couldn't save the picture."), findsOneWidget);
    expect(find.text('Picture saved.'), findsNothing);

    await _finish(tester);
  });

  testWidgets('a dismissed save dialog shows no toast', (
    WidgetTester tester,
  ) async {
    final _FakePictureOut out = _FakePictureOut()
      ..outcome = PictureSaveOutcome.dismissed;
    await _openFullScreen(tester, out);

    await _openMenu(tester);
    await tester.tap(find.text('Save as PNG'));
    await _renderUntil(tester, () => out.saves.isNotEmpty);

    expect(out.saves.single.$2, 'Field Notes meadow 2026.png');
    expect(find.text('Picture saved.'), findsNothing);
    expect(find.text("Couldn't save the picture."), findsNothing);
    expect(
      tester
          .widget<MeadowGlassButton>(find.byKey(meadowFullScreenSaveKey))
          .onPressed,
      isNotNull,
    );

    await _finish(tester);
  });
}
