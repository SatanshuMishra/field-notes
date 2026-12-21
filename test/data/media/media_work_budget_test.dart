import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/data/media/media_work_budget.dart';

void main() {
  test('a three hour take gets at least a quarter of its length to save', () {
    expect(
      mediaWorkBudget(const Duration(minutes: 1)),
      const Duration(seconds: 25),
    );
    expect(
      mediaWorkBudget(const Duration(minutes: 30)),
      const Duration(minutes: 7, seconds: 40),
    );
    expect(
      mediaWorkBudget(const Duration(hours: 3)),
      const Duration(minutes: 45, seconds: 10),
    );
  });
}
