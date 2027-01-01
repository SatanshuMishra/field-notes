import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/calendar/calendar.dart';
import 'package:field_notes/features/sound/sound_providers.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../sound/support/fake_sound_player.dart';

void main() {
  testWidgets('the next month arrow key turns the page', (
    WidgetTester tester,
  ) async {
    final FakeSoundPlayer player = FakeSoundPlayer();
    await tester.pumpWidget(
      ProviderScope(
        retry: (int retryCount, Object error) => null,
        overrides: <Override>[
          weekStartProvider.overrideWithValue(WeekStart.sunday),
          journaledDatesProvider.overrideWith(
            (Ref ref) => Stream<List<String>>.value(const <String>[]),
          ),
          daysInMonthProvider.overrideWith(
            (Ref ref, ({int year, int month}) args) =>
                Stream<List<Day>>.value(const <Day>[]),
          ),
          soundPlayerProvider.overrideWithValue(player),
          soundEnabledProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(platform: TargetPlatform.macOS),
          home: CalendarScreen(
            initialMonth: const MonthRef(2026, 7),
            today: DateTime(2026, 7, 15),
            onOpenDay: (BuildContext context, {required String date}) async {},
            onOpenToday: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('July 2026'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    expect(player.played, <String>['sounds/page_turn.wav']);
    expect(find.text('August 2026'), findsOneWidget);
    expect(find.text('July 2026'), findsNothing);
  });
}
