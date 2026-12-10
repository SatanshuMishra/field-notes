import 'dart:math';

import 'meadow_random.dart';

const int _shuffledCandidateSpan = 2147483647;

int meadowLandSeed({
  required int key,
  required int year,
  required Map<int, int> picks,
}) => picks[year] ?? meadowSeed(key, year);

int candidateLand({required int start, required int index}) =>
    index == 0 ? start : meadowSeed(start, index);

int shuffledCandidateIndex(Random random) =>
    1 + random.nextInt(_shuffledCandidateSpan);
