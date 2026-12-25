import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:field_notes/app/app.dart';
import 'package:field_notes/app/shell/shell_destination.dart';
import 'package:field_notes/bench/bench_plan.dart';
import 'package:field_notes/data/database/app_database.dart' show AppDatabase;
import 'package:field_notes/data/drafts/draft_paths.dart';
import 'package:field_notes/data/settings/drift_settings_repository.dart';
import 'package:field_notes/data/settings/journal_settings_store.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/model/meadow_view_state.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/widgets/meadow_full_screen.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_study_controls.dart';
import 'package:field_notes/features/onboarding/chapters/sample_year.dart';
import 'package:field_notes/features/onboarding/onboarding_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/state/database_provider.dart';
import 'package:field_notes/state/draft_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/media_provider.dart';
import 'package:field_notes/state/shell_navigation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:path/path.dart' as p;

const String benchResultsFolder = 'fn_bench';
const String benchResultLine = 'BENCH_RESULT';

const int _meadowKey = 24601;
const int _moodCycle = 7;
const int _entryCycle = 4;
const int _microsPerSecond = 1000000;
const Duration _readyLimit = Duration(minutes: 2);
const Duration _fullScreenHold = Duration(seconds: 3);
const Duration _fullScreenRest = Duration(seconds: 1);
const Duration _replayRest = Duration(seconds: 1);
const String _onboardingEntryDate = '2026-10-01';

Directory benchResultsDirectory() =>
    Directory(p.join(Directory.systemTemp.path, benchResultsFolder));

Future<List<File>> runBench(
  BenchPlan plan, {
  required Directory results,
}) async {
  await results.create(recursive: true);
  final List<File> written = <File>[];
  for (final BenchScenario scenario in plan.scenarios) {
    final File file = await _runScenario(scenario, plan, results);
    stdout.writeln('$benchResultLine ${file.path}');
    written.add(file);
  }
  return List<File>.unmodifiable(written);
}

class _BenchJournal {
  _BenchJournal._(this.root, this.database);

  final Directory root;
  final AppDatabase database;

  static Future<_BenchJournal> create(BenchScenario scenario) async {
    final Directory root = await Directory.systemTemp.createTemp(
      'fn_bench_journal_${scenario.name}_',
    );
    final AppDatabase database = AppDatabase(
      NativeDatabase(File(p.join(root.path, 'bench.sqlite'))),
    );
    final DriftSettingsRepository settings = DriftSettingsRepository(
      database,
      JournalSettingsStore(database, ChangeRecorder(database)),
    );
    await settings.setOnboardingStatus(
      scenario == BenchScenario.onboarding
          ? OnboardingStatus.pending
          : OnboardingStatus.done,
    );
    await settings.setMeadowPausesWhenInactive(false);
    await settings.setCheckForUpdatesAutomatically(false);
    await settings.setReminderEnabled(false);
    return _BenchJournal._(root, database);
  }

  List<Override> get overrides => <Override>[
    databaseProvider.overrideWithValue(database),
    mediaRootProvider.overrideWith(
      (Ref ref) async => Directory(p.join(root.path, mediaSubdir)),
    ),
    draftRootProvider.overrideWith(
      (Ref ref) async => Directory(p.join(root.path, draftsSubdir)),
    ),
  ];

  Future<void> dispose() async {
    try {
      await database.close();
    } finally {
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
    }
  }
}

String _dateOf(int year, int index) => DateTime.utc(
  year,
  1,
  1,
).add(Duration(days: index)).toIso8601String().substring(0, 10);

int _daysIn(int year) =>
    DateTime.utc(year + 1).difference(DateTime.utc(year)).inDays;

List<Day> _benchDays(int currentYear) => <Day>[
  for (final int year in <int>[currentYear - 1, currentYear])
    for (int index = 0; index < _daysIn(year); index++)
      Day(
        id: 'bench-${_dateOf(year, index)}',
        date: _dateOf(year, index),
        mood: moodOrder[(index * _moodCycle + index ~/ 5) % moodOrder.length],
        createdAt: 0,
        updatedAt: 0,
      ),
];

List<Override> _scenarioOverrides(BenchScenario scenario, int currentYear) {
  final List<Day> days = _benchDays(currentYear);
  final Map<String, int> entryCounts = <String, int>{
    for (int index = 0; index < days.length; index++)
      days[index].date: 1 + index % _entryCycle,
  };
  return <Override>[
    meadowKeyProvider.overrideWith((Ref ref) async => _meadowKey),
    if (scenario != BenchScenario.onboarding) ...<Override>[
      allDaysProvider.overrideWith((Ref ref) => Stream<List<Day>>.value(days)),
      journalEntryCountsProvider.overrideWith(
        (Ref ref) => Stream<Map<String, int>>.value(entryCounts),
      ),
    ],
    if (scenario == BenchScenario.onboarding)
      onboardingControllerProvider.overrideWithBuild(
        (Ref ref, OnboardingController controller) => OnboardingFlowRunning(
          chapter: OnboardingChapter.year,
          draft: OnboardingDraft(
            entryDate: _onboardingEntryDate,
            regionWeek: WeekStart.sunday,
            week: WeekStart.sunday,
            yearPicking: false,
            yearLand: sampleMeadowSeed,
          ),
        ),
      ),
  ];
}

Future<File> _runScenario(
  BenchScenario scenario,
  BenchPlan plan,
  Directory results,
) async {
  final _BenchJournal journal = await _BenchJournal.create(scenario);
  final int currentYear = DateTime.now().year;
  final ProviderContainer container = ProviderContainer(
    retry: (int retryCount, Object error) => null,
    overrides: <Override>[
      ...journal.overrides,
      ..._scenarioOverrides(scenario, currentYear),
    ],
  );
  final _BenchDriver driver = _BenchDriver(scenario, container);
  try {
    switch (scenario) {
      case BenchScenario.idle:
      case BenchScenario.fullscreen:
        container
            .read(shellNavigationProvider.notifier)
            .select(ShellDestination.garden);
      case BenchScenario.replay:
      case BenchScenario.day:
        container
            .read(shellNavigationProvider.notifier)
            .select(ShellDestination.garden);
        container
            .read(meadowViewStateProvider.notifier)
            .openYear(currentYear - 1, currentYear: currentYear);
      case BenchScenario.onboarding:
        break;
    }
    runApp(
      UncontrolledProviderScope(
        key: UniqueKey(),
        container: container,
        child: const FieldNotesApp(syncAvailable: false),
      ),
    );
    await _untilStagesReady(1, scenario);
    final _FrameLog log = _FrameLog(plan.seconds);
    SchedulerBinding.instance.addTimingsCallback(log.add);
    try {
      driver.start();
      await log.filled;
    } finally {
      driver.stop();
      SchedulerBinding.instance.removeTimingsCallback(log.add);
    }
    final File file = await _writeResult(scenario, log, results);
    runApp(const SizedBox.shrink());
    await SchedulerBinding.instance.endOfFrame;
    return file;
  } finally {
    container.dispose();
    await journal.dispose();
  }
}

class _FrameLog {
  _FrameLog(int seconds) : _span = seconds * _microsPerSecond {
    _watchdog = Timer(Duration(seconds: seconds * 2), _giveUp);
  }

  final int _span;
  final List<int> _presented = <int>[];
  final Completer<void> _done = Completer<void>();
  late final Timer _watchdog;
  bool _filled = false;

  Future<void> get filled => _done.future;

  bool get complete => _filled;

  List<int> get presented => List<int>.unmodifiable(_presented);

  void add(List<FrameTiming> batch) {
    if (_done.isCompleted) {
      return;
    }
    for (final FrameTiming timing in batch) {
      _presented.add(timing.timestampInMicroseconds(FramePhase.rasterFinish));
    }
    _presented.sort();
    if (_presented.length > 1 && _presented.last - _presented.first >= _span) {
      final int end = _presented.first + _span;
      _presented.removeWhere((int time) => time > end);
      _filled = true;
      _watchdog.cancel();
      _done.complete();
    }
  }

  void _giveUp() {
    if (!_done.isCompleted) {
      _done.complete();
    }
  }
}

Iterable<Element> _elements() sync* {
  final Element? root = WidgetsBinding.instance.rootElement;
  if (root == null) {
    return;
  }
  final List<Element> pending = <Element>[root];
  while (pending.isNotEmpty) {
    final Element element = pending.removeLast();
    yield element;
    final List<Element> children = <Element>[];
    element.visitChildElements(children.add);
    pending.addAll(children.reversed);
  }
}

List<MeadowStageState> _stages() => <MeadowStageState>[
  for (final Element element in _elements())
    if (element is StatefulElement && element.state is MeadowStageState)
      element.state as MeadowStageState,
];

Future<void> _untilStagesReady(int count, BenchScenario scenario) async {
  final Stopwatch waited = Stopwatch()..start();
  while (true) {
    final List<MeadowStageState> stages = _stages();
    if (stages.length >= count &&
        stages.every(
          // ignore: invalid_use_of_visible_for_testing_member
          (MeadowStageState stage) => stage.debugIsReady,
        )) {
      return;
    }
    if (waited.elapsed > _readyLimit) {
      throw StateError(
        'The ${scenario.name} meadow was not ready within $_readyLimit',
      );
    }
    SchedulerBinding.instance.scheduleFrame();
    await SchedulerBinding.instance.endOfFrame;
  }
}

bool _press(Key key) {
  for (final Element element in _elements()) {
    if (element.widget.key != key) {
      continue;
    }
    Pressable? pressable;
    void find(Element child) {
      if (pressable != null) {
        return;
      }
      if (child.widget is Pressable) {
        pressable = child.widget as Pressable;
        return;
      }
      child.visitChildElements(find);
    }

    if (element.widget is Pressable) {
      pressable = element.widget as Pressable;
    } else {
      element.visitChildElements(find);
    }
    final VoidCallback? onPressed = pressable?.onPressed;
    if (onPressed != null) {
      onPressed();
      return true;
    }
  }
  return false;
}

class _BenchDriver {
  _BenchDriver(this.scenario, this.container);

  final BenchScenario scenario;
  final ProviderContainer container;
  Timer? _timer;
  bool _running = false;

  void start() {
    _running = true;
    switch (scenario) {
      case BenchScenario.idle:
      case BenchScenario.onboarding:
        break;
      case BenchScenario.replay:
        _pressOrFail(meadowReplayKey);
        _timer = Timer.periodic(
          meadowReplayDuration + _replayRest,
          (Timer _) => _pressOrFail(meadowReplayKey),
        );
      case BenchScenario.day:
        _pressOrFail(meadowStudyPlayKey);
      case BenchScenario.fullscreen:
        unawaited(_cycleFullScreen());
    }
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  void _pressOrFail(Key key) {
    if (!_press(key)) {
      throw StateError('The ${scenario.name} bench found no control $key');
    }
  }

  Future<void> _cycleFullScreen() async {
    while (_running) {
      _pressOrFail(meadowFullScreenButtonKey);
      await _untilStagesReady(2, scenario);
      await Future<void>.delayed(_fullScreenHold);
      if (!_running) {
        return;
      }
      _pressOrFail(meadowFullScreenCloseKey);
      await Future<void>.delayed(_fullScreenRest);
    }
  }
}

Future<File> _writeResult(
  BenchScenario scenario,
  _FrameLog log,
  Directory results,
) async {
  final FlutterView view = PlatformDispatcher.instance.views.first;
  final double refreshHz = view.display.refreshRate;
  final List<int> presented = log.presented;
  final BenchVerdict verdict = benchVerdict(presented, refreshHz: refreshHz);
  final Map<String, Object?> result = <String, Object?>{
    'scenario': scenario.name,
    'window': <String, Object?>{
      'physicalWidth': view.physicalSize.width,
      'physicalHeight': view.physicalSize.height,
      'devicePixelRatio': view.devicePixelRatio,
    },
    'refreshHz': refreshHz,
    'windowFilled': log.complete,
    'presentedMicros': presented,
    'verdict': <String, Object?>{
      'rate': verdict.rate,
      'longestGapMicros': verdict.longestGapMicros,
      'passed': verdict.passed && log.complete,
    },
  };
  final String stamp = DateTime.now().toUtc().toIso8601String().replaceAll(
    RegExp(r'[^0-9]'),
    '',
  );
  final File file = File(p.join(results.path, '${scenario.name}-$stamp.json'));
  await file.writeAsString(jsonEncode(result), flush: true);
  return file;
}
