import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/model/meadow_view_state.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_full_screen.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/garden_harness.dart';
import '../../../support/tooltip_finder.dart';

const Size _phone = Size(384, 832);
const Size _window = Size(1140, 820);
const double _gestureBar = 24;
const Duration _frame = Duration(milliseconds: 16);

final DateTime _noon = DateTime.utc(2026, 9, 28, 18);
final SkyLocation _edmonton = resolveSkyLocation(
  'America/Edmonton',
  const Duration(hours: -6),
);

final List<Day> _days = <Day>[
  dayOf('2026-03-01', mood: Mood.happy),
  dayOf('2026-03-02', mood: Mood.calm),
];

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  required TargetPlatform platform,
}) async {
  final bool phone = platform == TargetPlatform.android;
  tester.view.physicalSize = phone ? _phone : _window;
  tester.view.devicePixelRatio = 1;
  if (phone) {
    tester.view.padding = const FakeViewPadding(top: 34, bottom: _gestureBar);
    tester.view.viewPadding = const FakeViewPadding(
      top: 34,
      bottom: _gestureBar,
    );
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    gardenHarness(
      const GardenScreen(),
      platform: platform,
      overrides: <Override>[
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(_days),
        ),
        journalEntryCountsProvider.overrideWith(
          (Ref ref) => Stream<Map<String, int>>.value(const <String, int>{}),
        ),
        meadowKeyProvider.overrideWith((Ref ref) async => 24601),
        skyClockProvider.overrideWithValue(() => _noon),
        skyLocationProvider.overrideWith((Ref ref) async => _edmonton),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
  return ProviderScope.containerOf(tester.element(find.byType(GardenScreen)));
}

Future<void> _enter(WidgetTester tester) async {
  await tester.tap(find.byKey(meadowFullScreenButtonKey));
  await tester.pump();
  await tester.pump();
  await tester.pump(meadowFullScreenFade + _frame);
}

bool _isAncestor(RenderObject ancestor, RenderObject node) {
  for (RenderObject? walk = node.parent; walk != null; walk = walk.parent) {
    if (identical(walk, ancestor)) {
      return true;
    }
  }
  return false;
}

const List<Key> _circles = <Key>[
  meadowFullScreenPlayKey,
  meadowSeasonButtonKey,
  meadowFullScreenSaveKey,
  meadowFullScreenCloseKey,
];

void _expectCentredRow(
  WidgetTester tester, {
  required Size screen,
  required double bottom,
}) {
  final List<Rect> circles = <Rect>[
    for (final Key key in _circles) tester.getRect(find.byKey(key)),
  ];
  for (final Rect circle in circles) {
    expect(circle.size, const Size(48, 48));
    expect(circle.bottom, bottom);
  }
  for (int index = 1; index < circles.length; index++) {
    expect(circles[index].left, closeTo(circles[index - 1].right + 8, 0.01));
  }
  expect(
    (circles.first.left + circles.last.right) / 2,
    closeTo(screen.width / 2, 0.01),
  );
  for (final Key key in _circles) {
    final GlassSurface glass = tester.widget<GlassSurface>(
      find.descendant(of: find.byKey(key), matching: find.byType(GlassSurface)),
    );
    expect(glass.tone, GlassTone.scene);
    expect(glass.borderRadius, const BorderRadius.all(Radius.circular(24)));
  }
  expect(
    tester.widgetList(find.byType(MeadowGlassButton)),
    hasLength(_circles.length),
  );
}

void main() {
  testWidgets(
    'full screen puts four glass circles in a centred bottom row on the '
    'phone and on macOS, with no title or dock',
    (WidgetTester tester) async {
      final ProviderContainer phone = await _pump(
        tester,
        platform: TargetPlatform.android,
      );
      await _enter(tester);
      expect(phone.read(meadowViewStateProvider).fullScreen, isNotNull);
      expect(
        tester.widget<MeadowStage>(find.byType(MeadowStage)).mode,
        MeadowSceneMode.full,
      );

      _expectCentredRow(
        tester,
        screen: _phone,
        bottom: _phone.height - _gestureBar - 12,
      );
      expect(findTooltip('Play the day'), findsOneWidget);
      expect(findTooltip('Save a picture'), findsOneWidget);
      expect(findTooltip('Leave full screen'), findsOneWidget);
      expect(find.bySemanticsLabel('Leave full screen'), findsOneWidget);
      expect(find.text('Play the day'), findsNothing);
      expect(find.text('2026'), findsNothing);
      expect(find.byKey(meadowTitleBlockKey), findsNothing);
      expect(find.byKey(meadowDockKey), findsNothing);

      await tester.tap(find.byKey(meadowFullScreenCloseKey));
      await tester.pump();
      await tester.pump(meadowFullScreenFade + _frame);
      expect(phone.read(meadowViewStateProvider).fullScreen, isNull);
      await tester.pumpWidget(const SizedBox());

      final ProviderContainer mac = await _pump(
        tester,
        platform: TargetPlatform.macOS,
      );
      expect(findTooltip('Full screen (F)'), findsOneWidget);
      await _enter(tester);
      expect(mac.read(meadowViewStateProvider).fullScreen, isNotNull);
      final MeadowStage stage = tester.widget<MeadowStage>(
        find.byType(MeadowStage),
      );
      expect(stage.mode, MeadowSceneMode.full);
      expect(stage.compact, isFalse);
      _expectCentredRow(tester, screen: _window, bottom: _window.height - 20);
      expect(findTooltip('Leave full screen (F)'), findsOneWidget);
      expect(find.bySemanticsLabel('Leave full screen'), findsOneWidget);
      expect(find.byKey(meadowDockKey), findsNothing);
      expect(find.byKey(meadowTitleBlockKey), findsNothing);
      expect(find.byKey(meadowFullScreenButtonKey), findsNothing);
      expect(find.text('Every day, a bloom'), findsNothing);

      await tester.tap(find.byKey(meadowFullScreenCloseKey));
      await tester.pump();
      await tester.pump(meadowFullScreenFade + _frame);
      expect(mac.read(meadowViewStateProvider).fullScreen, isNull);
      expect(findTooltip('Full screen (F)'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'the full-screen buttons keep their own blur and their own shadow',
    (WidgetTester tester) async {
      await _pump(tester, platform: TargetPlatform.android);
      await _enter(tester);
      expect(find.byType(MeadowGlassButton), findsNWidgets(_circles.length));
      expect(find.byType(MeadowDockShadows), findsNothing);
      for (final Key key in _circles) {
        expect(
          tester.widget<MeadowGlassButton>(find.byKey(key)).grouped,
          isFalse,
          reason: '$key',
        );
        final RenderBackdropFilter blur = tester
            .renderObject<RenderBackdropFilter>(
              find.descendant(
                of: find.byKey(key),
                matching: find.byType(BackdropFilter),
              ),
            );
        expect(blur.backdropKey, isNull, reason: '$key');
        final List<RenderCustomPaint> shadows = <RenderCustomPaint>[
          for (final RenderCustomPaint paint
              in tester.renderObjectList<RenderCustomPaint>(
                find.descendant(
                  of: find.byKey(key),
                  matching: find.byType(CustomPaint),
                ),
              ))
            if (paint.foregroundPainter is GlassShadowPainter) paint,
        ];
        expect(shadows, hasLength(1), reason: '$key');
        final RenderCustomPaint shadow = shadows.single;
        expect(_isAncestor(shadow, blur), isTrue, reason: '$key');
        final GlassShadowPainter painter =
            shadow.foregroundPainter! as GlassShadowPainter;
        expect(painter.shadows, GlassColors.scene.shadows, reason: '$key');
        expect(
          painter.borderRadius,
          const BorderRadius.all(Radius.circular(meadowPhoneControlHeight / 2)),
          reason: '$key',
        );
      }
      await tester.pumpWidget(const SizedBox());
    },
  );
}
