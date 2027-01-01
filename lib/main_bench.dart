import 'dart:io';

import 'package:field_notes/bench/bench_plan.dart';
import 'package:field_notes/bench/bench_runner.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final BenchPlan plan = benchPlanOf(Platform.environment);
    await runBench(plan, results: benchResultsDirectory());
  } on Object catch (error) {
    stderr.writeln('The bench stopped: $error');
    await stderr.flush();
    exit(1);
  }
  await stdout.flush();
  exit(0);
}
