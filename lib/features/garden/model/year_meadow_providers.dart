import 'dart:async';

import 'package:field_notes/data/settings/settings_keys.dart';
import 'package:field_notes/features/garden/model/year_meadow_calendar.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'year_meadow_providers.g.dart';

const int _yearMeadowLockHour = 23;

@Riverpod(keepAlive: true)
Future<Map<int, int>> meadowYearLands(Ref ref) {
  _watchSettingsUnder(ref, SettingsKeys.meadowLandPrefix);
  return ref.watch(settingsRepositoryProvider).yearLands();
}

@Riverpod(keepAlive: true)
Future<Set<int>> meadowReplayedYears(Ref ref) {
  _watchSettingsUnder(ref, SettingsKeys.meadowReplayedPrefix);
  return ref.watch(settingsRepositoryProvider).meadowReplayedYears();
}

@Riverpod(keepAlive: true)
Future<YearMeadowMoment> yearMeadowMoment(Ref ref) async {
  final DateTime Function() clock = ref.watch(skyClockProvider);
  final DateTime local = clock().toLocal();
  final DateTime next = _nextYearMeadowBoundary(local);
  final Timer boundary = Timer(next.difference(local), ref.invalidateSelf);
  final AppLifecycleListener lifecycle = AppLifecycleListener(
    onResume: () {
      if (!clock().toLocal().isBefore(next)) {
        ref.invalidateSelf();
      }
    },
  );
  ref.onDispose(() {
    boundary.cancel();
    lifecycle.dispose();
  });
  final (Map<int, int> picks, Set<int> replayed) = await (
    ref.watch(meadowYearLandsProvider.future),
    ref.watch(meadowReplayedYearsProvider.future),
  ).wait;
  return yearMeadowAt(local, picks: picks, replayed: replayed);
}

@Riverpod(keepAlive: true)
int? meadowNeedsPick(Ref ref) {
  final YearMeadowMoment? moment = ref.watch(yearMeadowMomentProvider).value;
  return moment != null && moment.needsPick ? moment.currentYear : null;
}

void _watchSettingsUnder(Ref ref, String prefix) {
  ref.watch(
    journalSettingChangesProvider.select(
      (AsyncValue<Map<String, String>> settings) =>
          _settingsSignature(settings.value, prefix),
    ),
  );
}

String _settingsSignature(Map<String, String>? settings, String prefix) {
  final List<String> keys =
      (settings?.keys ?? const <String>[])
          .where((String key) => key.startsWith(prefix))
          .toList()
        ..sort();
  return keys.map((String key) => '$key=${settings![key]}').join('\n');
}

DateTime _nextYearMeadowBoundary(DateTime local) {
  final DateTime midnight = DateTime(local.year, local.month, local.day + 1);
  final DateTime lock = DateTime(local.year, 12, 31, _yearMeadowLockHour);
  return local.isBefore(lock) && midnight.isAfter(lock) ? lock : midnight;
}
