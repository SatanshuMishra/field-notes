import 'dart:math';

import 'package:field_notes/features/garden/model/meadow_land.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an unpicked year grows on the land it has today', () {
    expect(
      meadowLandSeed(key: 99, year: 2026, picks: const <int, int>{}),
      meadowSeed(99, 2026),
    );
    expect(
      meadowLandSeed(key: 99, year: 2027, picks: const <int, int>{}),
      meadowSeed(99, 2027),
    );
  });

  test('a picked year grows on its pick and other years keep theirs', () {
    const Map<int, int> picks = <int, int>{2027: 555};

    expect(meadowLandSeed(key: 99, year: 2027, picks: picks), 555);
    expect(
      meadowLandSeed(key: 99, year: 2026, picks: picks),
      meadowSeed(99, 2026),
    );
  });

  test('candidate lands are a stable list from the opening land', () {
    expect(candidateLand(start: 7, index: 0), 7);
    expect(candidateLand(start: 7, index: 3), meadowSeed(7, 3));
    expect(candidateLand(start: 7, index: 3), meadowSeed(7, 3));
  });

  test('a shuffle lands on a candidate from 1 to 2147483647', () {
    final int first = shuffledCandidateIndex(Random(1));
    final int second = shuffledCandidateIndex(Random(2));

    expect(first, inInclusiveRange(1, 2147483647));
    expect(second, inInclusiveRange(1, 2147483647));
    expect(first, isNot(second));
  });
}
