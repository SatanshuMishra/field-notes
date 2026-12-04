import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/features/day_detail/day_detail_header.dart';
import 'package:field_notes/features/day_detail/day_detail_panel.dart';
import 'package:field_notes/features/day_detail/day_detail_providers.dart';
import 'package:field_notes/features/sound/sound_providers.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/state.dart';

import '../capture/core/capture_test_support.dart' show FakeDraftStore;
import '../sound/support/fake_sound_player.dart';
import 'support/day_detail_harness.dart';

void main() {
  testWidgets('the earlier day arrow turns the page', (
    WidgetTester tester,
  ) async {
    final FakeSoundPlayer player = FakeSoundPlayer();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          journalRepositoryProvider.overrideWithValue(FakeJournalRepository()),
          draftStoreProvider.overrideWith((Ref ref) => FakeDraftStore()),
          dayDetailMediaResolverProvider.overrideWith(
            (Ref ref) => FakeMediaResolver(),
          ),
          todayClockProvider.overrideWithValue(() => DateTime(2026, 9, 30, 9)),
          soundPlayerProvider.overrideWithValue(player),
          soundEnabledProvider.overrideWithValue(true),
        ],
        child: dayDetailHarness(const DayDetailPanel(date: '2026-09-28')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Monday, September 28'), findsOneWidget);

    await tester.tap(find.byKey(dayDetailEarlierDayKey));
    await tester.pumpAndSettle();

    expect(player.played, <String>['sounds/page_turn.wav']);
    expect(find.text('Sunday, September 27'), findsOneWidget);
    expect(find.text('Monday, September 28'), findsNothing);
  });
}
