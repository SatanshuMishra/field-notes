import 'dart:ui';

import 'package:field_notes/bench/bench_plan.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _evenly(int count, int spanMicros) => <int>[
  for (int index = 0; index < count; index++)
    (index * spanMicros / (count - 1)).round(),
];

void main() {
  test('a bench plan reads its scenarios, window size and length from the environment', () {
    final BenchPlan given = benchPlanOf(<String, String>{
      'BENCH_PLAN': 'idle,replay,day,onboarding,fullscreen',
      'BENCH_SIZE': '2560x1440',
      'BENCH_SECONDS': '20',
      'BENCH_WINDOW': 'float',
    });
    final BenchPlan defaults = benchPlanOf(<String, String>{});
    const List<BenchScenario> all = <BenchScenario>[
      BenchScenario.idle,
      BenchScenario.replay,
      BenchScenario.day,
      BenchScenario.onboarding,
      BenchScenario.fullscreen,
    ];

    expect(given.scenarios, all);
    expect(given.size, const Size(2560, 1440));
    expect(given.seconds, 20);
    expect(given.floating, isTrue);
    expect(defaults.scenarios, all);
    expect(defaults.size, isNull);
    expect(defaults.seconds, 30);
    expect(defaults.floating, isFalse);
    expect(
      () => benchPlanOf(<String, String>{'BENCH_PLAN': 'idle,spin'}),
      throwsA(
        isA<FormatException>().having(
          (FormatException error) => error.message,
          'message',
          contains('spin'),
        ),
      ),
    );
  });

  test('the bench verdict passes within one frame a second of the refresh rate and fails on a gap of two intervals', () {
    final List<int> steady = <int>[
      for (int index = 0; index < 1801; index++) index * 16667,
    ];
    final List<int> stalled = <int>[
      for (int index = 0; index < 1801; index++)
        index * 16667 + (index >= 900 ? 33400 - 16667 : 0),
    ];

    final BenchVerdict a = benchVerdict(steady, refreshHz: 60);
    final BenchVerdict b = benchVerdict(stalled, refreshHz: 60);
    final BenchVerdict c = benchVerdict(_evenly(1741, 30000000), refreshHz: 60);
    final BenchVerdict d = benchVerdict(
      _evenly(3571, 30000000),
      refreshHz: 120,
    );

    expect(a.rate, closeTo(60.0, 0.1));
    expect(a.longestGapMicros, 16667);
    expect(a.passed, isTrue);
    expect(b.longestGapMicros, 33400);
    expect(b.passed, isFalse);
    expect(c.rate, closeTo(58.0, 0.1));
    expect(c.passed, isFalse);
    expect(d.rate, closeTo(119.0, 0.1));
    expect(d.passed, isTrue);
  });
}
