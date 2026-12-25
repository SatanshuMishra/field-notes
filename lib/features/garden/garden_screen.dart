import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/settings/settings_providers.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';

import 'model/meadow_key_provider.dart';
import 'model/meadow_land.dart';
import 'model/meadow_view_state.dart';
import 'model/meadow_year.dart';
import 'model/year_meadow_calendar.dart';
import 'model/year_meadow_providers.dart';
import 'scene/meadow_stage.dart';
import 'sky/sky_location.dart';
import 'sky/sky_location_provider.dart';
import 'sky/sky_time.dart';
import 'widgets/garden_view.dart';
import 'widgets/meadow_full_screen.dart';
import 'widgets/meadow_picker_page.dart';
import 'widgets/meadow_year_picker.dart';
import 'widgets/next_year_widgets.dart';

const String meadowErrorMessage = 'Your meadow could not be loaded right now.';

class GardenScreen extends ConsumerStatefulWidget {
  const GardenScreen({super.key, this.fullScreen});

  final MeadowFullScreenRequest? fullScreen;

  @override
  ConsumerState<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends ConsumerState<GardenScreen> {
  late final MeadowViewState _view;
  _MeadowYears? _years;
  bool _pickOffered = false;
  bool _panToGrown = false;

  bool get _hosted => widget.fullScreen == null;

  @override
  void initState() {
    super.initState();
    _view = ref.read(meadowViewStateProvider.notifier);
    if (_hosted) {
      ref.listenManual<int?>(
        meadowNeedsPickProvider,
        (int? previous, int? year) => _offerPick(year),
        fireImmediately: true,
      );
    }
  }

  void _offerPick(int? year) {
    if (year == null || _pickOffered) {
      return;
    }
    _pickOffered = true;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (mounted) {
        unawaited(_pickLand(year, panAfter: true));
      }
    });
  }

  Future<void> _pickLand(int year, {required bool panAfter}) async {
    final int? kept = await Navigator.of(context)
        .push<int?>(meadowPickerRoute(year));
    if (!mounted || kept == null) {
      return;
    }
    if (panAfter) {
      setState(() => _panToGrown = true);
    }
    showTransientToast(context, meadowPickerKeptLine(year));
  }

  void _replay(int year, {required int currentYear}) {
    _view.openYear(year, currentYear: currentYear);
    unawaited(_markReplayed(year));
  }

  Future<void> _markReplayed(int year) async {
    try {
      await ref.read(settingsRepositoryProvider).setMeadowReplayed(year);
    } catch (error) {
      debugPrint('Could not mark the meadow of $year replayed: $error');
      return;
    }
    if (mounted) {
      ref.invalidate(meadowReplayedYearsProvider);
    }
  }

  Widget? _cornerFor(
    YearMeadowMoment? moment, {
    required int shownYear,
    required int currentYear,
  }) {
    if (!_hosted || moment == null || shownYear != currentYear) {
      return null;
    }
    final int nextYear = moment.nextYear;
    final NextYearButton button = moment.nextYearButton;
    final int? replayYear = moment.replayYear;
    return switch (button) {
      NextYearButton.open ||
      NextYearButton.kept ||
      NextYearButton.locked => YearCircleButton.nextYear(
        year: nextYear,
        quiet: button != NextYearButton.open,
        onPressed: () => unawaited(_pickLand(nextYear, panAfter: false)),
      ),
      NextYearButton.hidden =>
        replayYear == null
            ? null
            : YearCircleButton.replay(
                year: replayYear,
                onPressed: () => _replay(replayYear, currentYear: currentYear),
              ),
    };
  }

  MeadowNextYearRow? _nextYearRowFor(YearMeadowMoment? moment) {
    if (!_hosted || moment == null || !moment.listsNextYear) {
      return null;
    }
    final int nextYear = moment.nextYear;
    final NextYearButton button = moment.nextYearButton;
    return MeadowNextYearRow(
      year: nextYear,
      kept: button == NextYearButton.kept || button == NextYearButton.locked,
      locked: button == NextYearButton.locked,
      onOpen: () => unawaited(_pickLand(nextYear, panAfter: false)),
    );
  }

  @override
  void dispose() {
    if (widget.fullScreen == null) {
      scheduleMicrotask(_view.backToThisYear);
    }
    super.dispose();
  }

  _MeadowYears _yearsOf({
    required List<Day> days,
    required Map<String, int> counts,
    required DateTime today,
  }) {
    final _MeadowYears? cached = _years;
    if (cached != null && cached.holds(days, counts, today)) {
      return cached;
    }
    final _MeadowYears built = _MeadowYears.build(
      days: days,
      counts: counts,
      today: today,
    );
    _years = built;
    return built;
  }

  void _openFullScreen(
    MeadowFullScreenRequest request, {
    required MeadowYear year,
    required int seed,
  }) {
    ref.read(meadowViewStateProvider.notifier).openFullScreen(request);
    unawaited(
      openMeadowFullScreen(
        context,
        request: request,
        year: year,
        seed: seed,
        compact: meadowIsCompact(context),
      ),
    );
  }

  void _leaveFullScreen(MeadowFullScreenRequest request) {
    if (ModalRoute.isCurrentOf(context) ?? false) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime today = ref.watch(skyClockProvider)().toLocal();
    final int currentYear = today.year;
    final int? studyYear = ref.watch(meadowViewStateProvider).studyYear;
    final int shownYear = studyYear ?? currentYear;
    final AsyncValue<List<Day>> days = ref.watch(allDaysProvider);
    final AsyncValue<Map<String, int>> counts = ref.watch(
      journalEntryCountsProvider,
    );
    final AsyncValue<int> key = ref.watch(meadowKeyProvider);
    final SkyMoment moment = ref.watch(skyTimeProvider);
    final SkyLocation location =
        ref.watch(skyLocationProvider).value ??
        resolveSkyLocation(null, DateTime.now().timeZoneOffset);
    final bool pausesWhenInactive = ref.watch(meadowPausesWhenInactiveProvider);
    final Map<int, int> picks =
        ref.watch(meadowYearLandsProvider).value ?? const <int, int>{};
    final YearMeadowMoment? yearMoment = _hosted
        ? ref.watch(yearMeadowMomentProvider).value
        : null;
    final bool study = studyYear != null;
    if (days.hasError || counts.hasError || key.hasError) {
      return MeadowPageNotice(
        year: shownYear,
        study: study,
        child: const _MeadowError(),
      );
    }
    final List<Day>? dayList = days.value;
    final Map<String, int>? countMap = counts.value;
    final int? meadowKey = key.value;
    if (dayList == null || countMap == null || meadowKey == null) {
      return MeadowPageNotice(
        year: shownYear,
        study: study,
        child: const _MeadowLoading(),
      );
    }
    final _MeadowYears years = _yearsOf(
      days: dayList,
      counts: countMap,
      today: today,
    );
    final MeadowYear shown = years.of(shownYear);
    final int seed = meadowLandSeed(
      key: meadowKey,
      year: shown.year,
      picks: picks,
    );
    final MeadowFullScreenRequest? fullScreen = widget.fullScreen;
    final SkyTime sky = ref.read(skyTimeProvider.notifier);
    final MeadowViewState view = ref.read(meadowViewStateProvider.notifier);
    return MeadowPage(
      year: shown,
      years: years.listed,
      currentYear: currentYear,
      seed: seed,
      moment: moment,
      today: today,
      location: location,
      fullScreen: fullScreen,
      pausesWhenInactive: pausesWhenInactive,
      corner: _cornerFor(
        yearMoment,
        shownYear: shown.year,
        currentYear: currentYear,
      ),
      nextYear: _nextYearRowFor(yearMoment),
      panToGrown: _panToGrown,
      seasonPick: meadowSeasonPickOf(ref),
      onSeasonPick: (SeasonPick pick) =>
          unawaited(saveMeadowSeasonPick(context, ref, pick)),
      onNow: sky.now,
      onFastForward: sky.toggleFastForward,
      onPickYear: (int year) => view.openYear(year, currentYear: currentYear),
      onBack: view.backToThisYear,
      onFullScreen: fullScreen == null
          ? (MeadowFullScreenRequest request) =>
                _openFullScreen(request, year: shown, seed: seed)
          : _leaveFullScreen,
    );
  }
}

class _MeadowYears {
  const _MeadowYears._({
    required this.days,
    required this.counts,
    required this.today,
    required this.listed,
  });

  factory _MeadowYears.build({
    required List<Day> days,
    required Map<String, int> counts,
    required DateTime today,
  }) {
    final DateTime date = DateTime(today.year, today.month, today.day);
    return _MeadowYears._(
      days: days,
      counts: counts,
      today: date,
      listed: List<MeadowYear>.unmodifiable(<MeadowYear>[
        for (final int year in meadowYears(
          days: days,
          journaledDates: counts.keys,
          currentYear: date.year,
        ))
          MeadowYear.build(
            days: days,
            entryCounts: counts,
            year: year,
            today: date,
          ),
      ]),
    );
  }

  final List<Day> days;
  final Map<String, int> counts;
  final DateTime today;
  final List<MeadowYear> listed;

  bool holds(List<Day> days, Map<String, int> counts, DateTime today) =>
      identical(this.days, days) &&
      identical(this.counts, counts) &&
      this.today.year == today.year &&
      this.today.month == today.month &&
      this.today.day == today.day;

  MeadowYear of(int year) {
    for (final MeadowYear listedYear in listed) {
      if (listedYear.year == year) {
        return listedYear;
      }
    }
    return MeadowYear.build(
      days: days,
      entryCounts: counts,
      year: year,
      today: today,
    );
  }
}

class _MeadowLoading extends StatelessWidget {
  const _MeadowLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        meadowLoadingMessage,
        textAlign: TextAlign.center,
        style: context.textStyles.captionSans,
      ),
    );
  }
}

class _MeadowError extends StatelessWidget {
  const _MeadowError();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: EmptyStatePlaceholder(
          message: meadowErrorMessage,
          messageStyle: context.textStyles.bodySerif,
        ),
      ),
    );
  }
}
