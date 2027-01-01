import 'dart:ui';

enum BenchScenario { idle, replay, day, onboarding, fullscreen }

const String benchPlanKey = 'BENCH_PLAN';
const String benchSizeKey = 'BENCH_SIZE';
const String benchSecondsKey = 'BENCH_SECONDS';
const String benchWindowKey = 'BENCH_WINDOW';

const int _defaultSeconds = 30;
const String _floatingWindow = 'float';
const String _normalWindow = 'normal';
const int _microsPerSecond = 1000000;
const int _longestSize = 100000;
const int _longestSeconds = 86400;

final RegExp _sizePattern = RegExp(r'^([1-9][0-9]{0,5})x([1-9][0-9]{0,5})$');
final RegExp _secondsPattern = RegExp(r'^[1-9][0-9]{0,5}$');

class BenchPlan {
  const BenchPlan({
    required this.scenarios,
    required this.size,
    required this.seconds,
    required this.floating,
  });

  final List<BenchScenario> scenarios;
  final Size? size;
  final int seconds;
  final bool floating;
}

BenchPlan benchPlanOf(Map<String, String> environment) {
  return BenchPlan(
    scenarios: List<BenchScenario>.unmodifiable(
      _scenariosOf(environment[benchPlanKey]),
    ),
    size: _sizeOf(environment[benchSizeKey]),
    seconds: _secondsOf(environment[benchSecondsKey]),
    floating: _floatingOf(environment[benchWindowKey]),
  );
}

List<BenchScenario> _scenariosOf(String? value) {
  if (value == null) {
    return BenchScenario.values;
  }
  final Map<String, BenchScenario> byName = <String, BenchScenario>{
    for (final BenchScenario scenario in BenchScenario.values)
      scenario.name: scenario,
  };
  final List<String> names = value
      .split(',')
      .map((String name) => name.trim())
      .toList();
  return <BenchScenario>[
    for (final String name in names)
      byName[name] ??
          (throw FormatException(
            '$benchPlanKey names an unknown scenario "$name"; '
            'known scenarios are ${byName.keys.join(', ')}',
          )),
  ];
}

Size? _sizeOf(String? value) {
  if (value == null) {
    return null;
  }
  final RegExpMatch? match = _sizePattern.firstMatch(value.trim());
  final int? width = match == null ? null : int.parse(match.group(1)!);
  final int? height = match == null ? null : int.parse(match.group(2)!);
  if (width == null ||
      height == null ||
      width > _longestSize ||
      height > _longestSize) {
    throw FormatException(
      '$benchSizeKey must be WIDTHxHEIGHT in logical pixels, not "$value"',
    );
  }
  return Size(width.toDouble(), height.toDouble());
}

int _secondsOf(String? value) {
  if (value == null) {
    return _defaultSeconds;
  }
  final String trimmed = value.trim();
  final int? seconds = _secondsPattern.hasMatch(trimmed)
      ? int.parse(trimmed)
      : null;
  if (seconds == null || seconds > _longestSeconds) {
    throw FormatException(
      '$benchSecondsKey must be a whole number of seconds, not "$value"',
    );
  }
  return seconds;
}

bool _floatingOf(String? value) {
  return switch (value?.trim()) {
    null || _normalWindow => false,
    _floatingWindow => true,
    _ => throw FormatException(
      '$benchWindowKey must be $_floatingWindow or $_normalWindow, '
      'not "$value"',
    ),
  };
}

class BenchVerdict {
  const BenchVerdict({
    required this.rate,
    required this.longestGapMicros,
    required this.passed,
  });

  final double rate;
  final int longestGapMicros;
  final bool passed;
}

BenchVerdict benchVerdict(
  List<int> presentedMicros, {
  required double refreshHz,
}) {
  if (!refreshHz.isFinite || refreshHz <= 0) {
    throw ArgumentError.value(refreshHz, 'refreshHz', 'must be above 0');
  }
  final List<int> times = List<int>.of(presentedMicros)..sort();
  if (times.length < 2 || times.last == times.first) {
    return const BenchVerdict(rate: 0, longestGapMicros: 0, passed: false);
  }
  int longestGap = 0;
  for (int index = 1; index < times.length; index++) {
    final int gap = times[index] - times[index - 1];
    if (gap > longestGap) {
      longestGap = gap;
    }
  }
  final double seconds = (times.last - times.first) / _microsPerSecond;
  final double rate = (times.length - 1) / seconds;
  return BenchVerdict(
    rate: rate,
    longestGapMicros: longestGap,
    passed:
        rate >= refreshHz - 1 && longestGap < 2 * _microsPerSecond / refreshHz,
  );
}
