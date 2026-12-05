import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/features/entry_cards/compact/log_preview.dart';

void main() {
  test('the suggested name is the weekday and part of the day', () {
    expect(suggestedLogName(DateTime(2026, 9, 25, 19, 30)), 'Friday evening');
    expect(suggestedLogName(DateTime(2026, 9, 28, 8, 5)), 'Monday morning');
    expect(suggestedLogName(DateTime(2026, 9, 27, 23, 10)), 'Sunday night');
    expect(suggestedLogName(DateTime(2026, 9, 29, 12, 0)), 'Tuesday afternoon');
  });

  test('the suggested name uses the parts of the day of the log stamp', () {
    for (int hour = 0; hour < 24; hour++) {
      expect(
        suggestedLogName(DateTime(2026, 9, 25, hour)),
        'Friday ${partOfDayFor(hour)}',
        reason: 'hour $hour',
      );
    }
  });
}
