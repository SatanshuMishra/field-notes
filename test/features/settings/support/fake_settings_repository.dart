import 'dart:async';

import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/domain/settings/settings.dart';

class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository({
    this.initial = AppSettings.defaults,
    this.writeError,
    this.storageMode = StorageMode.onDevice,
    this.storedValues = true,
    this._meadowKey = 24601,
    this.failMeadowKey = false,
    Map<int, int> yearLands = const <int, int>{},
    Set<int> replayedYears = const <int>{},
  }) : _yearLands = Map<int, int>.of(yearLands),
       _replayedYears = Set<int>.of(replayedYears);

  final AppSettings initial;
  final Object? writeError;
  final bool storedValues;
  final bool failMeadowKey;
  final int _meadowKey;
  final Map<int, int> _yearLands;
  final Set<int> _replayedYears;

  @override
  final StorageMode storageMode;

  final StreamController<AppSettings> _settings =
      StreamController<AppSettings>.broadcast();
  final List<bool> reminderEnabledWrites = <bool>[];
  final List<ReminderTime> reminderTimeWrites = <ReminderTime>[];
  final List<ReminderSchedule> reminderScheduleWrites = <ReminderSchedule>[];
  final List<bool> soundEnabledWrites = <bool>[];
  final List<TextSize> textSizeWrites = <TextSize>[];
  final List<WeekStart> weekStartWrites = <WeekStart>[];
  final List<bool> spellCheckEnabledWrites = <bool>[];
  final List<bool> notificationPermissionAskedWrites = <bool>[];
  final List<bool> reflectionPromptsEnabledWrites = <bool>[];
  final List<OnboardingStatus> onboardingStatusWrites = <OnboardingStatus>[];
  final List<Appearance> appearanceWrites = <Appearance>[];
  final List<bool> sidebarCollapsedWrites = <bool>[];
  final List<bool> meadowPausesWhenInactiveWrites = <bool>[];
  final List<SeasonPick> meadowSeasonPickWrites = <SeasonPick>[];
  final List<bool> keepAllMediaOnDeviceWrites = <bool>[];
  final List<bool> allowMobileDataForMediaWrites = <bool>[];
  final List<bool> checkForUpdatesAutomaticallyWrites = <bool>[];
  final List<String?> audioInputIdWrites = <String?>[];
  final List<InputProfile> inputProfileWrites = <InputProfile>[];
  final List<int> inputVolumeWrites = <int>[];
  final List<String?> audioOutputIdWrites = <String?>[];
  final List<int> outputVolumeWrites = <int>[];
  final List<({int year, int seed})> yearLandWrites =
      <({int year, int seed})>[];
  final List<int> meadowReplayedWrites = <int>[];
  late AppSettings _latest = initial;

  void emit(AppSettings settings) {
    _latest = settings;
    _settings.add(settings);
  }

  @override
  Future<AppSettings> load() async => _latest;

  @override
  Stream<AppSettings> watch() async* {
    yield _latest;
    yield* _settings.stream;
  }

  @override
  Future<void> setReminderEnabled(bool value) async {
    _failIfConfigured();
    reminderEnabledWrites.add(value);
  }

  @override
  Future<void> setReminderTime(ReminderTime value) async {
    _failIfConfigured();
    reminderTimeWrites.add(value);
  }

  @override
  Future<void> setReminderSchedule(ReminderSchedule value) async {
    _failIfConfigured();
    reminderScheduleWrites.add(value);
  }

  @override
  Future<void> setSoundEnabled(bool value) async {
    _failIfConfigured();
    soundEnabledWrites.add(value);
  }

  @override
  Future<void> setTextSize(TextSize value) async {
    _failIfConfigured();
    textSizeWrites.add(value);
  }

  @override
  Future<void> setWeekStart(WeekStart value) async {
    _failIfConfigured();
    weekStartWrites.add(value);
  }

  @override
  Future<void> setSpellCheckEnabled(bool value) async {
    _failIfConfigured();
    spellCheckEnabledWrites.add(value);
  }

  @override
  Future<void> setNotificationPermissionAsked(bool value) async {
    _failIfConfigured();
    notificationPermissionAskedWrites.add(value);
  }

  @override
  Future<void> setReflectionPromptsEnabled(bool value) async {
    _failIfConfigured();
    reflectionPromptsEnabledWrites.add(value);
  }

  @override
  Future<void> setOnboardingStatus(OnboardingStatus value) async {
    _failIfConfigured();
    onboardingStatusWrites.add(value);
  }

  @override
  Future<void> setAppearance(Appearance value) async {
    _failIfConfigured();
    appearanceWrites.add(value);
    emit(_latest.copyWith(appearance: value));
  }

  @override
  Future<void> setSidebarCollapsed(bool value) async {
    _failIfConfigured();
    sidebarCollapsedWrites.add(value);
    emit(_latest.copyWith(sidebarCollapsed: value));
  }

  @override
  Future<void> setAudioInputId(String? value) async {
    _failIfConfigured();
    audioInputIdWrites.add(value);
    emit(
      value == null
          ? _latest.copyWith(clearAudioInputId: true)
          : _latest.copyWith(audioInputId: value),
    );
  }

  @override
  Future<void> setInputProfile(InputProfile value) async {
    _failIfConfigured();
    inputProfileWrites.add(value);
    emit(_latest.copyWith(inputProfile: value));
  }

  @override
  Future<void> setInputVolume(int value) async {
    _failIfConfigured();
    inputVolumeWrites.add(value);
    emit(_latest.copyWith(inputVolume: value));
  }

  @override
  Future<void> setAudioOutputId(String? value) async {
    _failIfConfigured();
    audioOutputIdWrites.add(value);
    emit(
      value == null
          ? _latest.copyWith(clearAudioOutputId: true)
          : _latest.copyWith(audioOutputId: value),
    );
  }

  @override
  Future<void> setOutputVolume(int value) async {
    _failIfConfigured();
    outputVolumeWrites.add(value);
    emit(_latest.copyWith(outputVolume: value.clamp(0, 100)));
  }

  @override
  Future<void> setMeadowPausesWhenInactive(bool value) async {
    _failIfConfigured();
    meadowPausesWhenInactiveWrites.add(value);
    emit(_latest.copyWith(meadowPausesWhenInactive: value));
  }

  @override
  Future<void> setMeadowSeasonPick(SeasonPick value) async {
    _failIfConfigured();
    meadowSeasonPickWrites.add(value);
    emit(_latest.copyWith(meadowSeasonPick: value));
  }

  @override
  Future<void> setKeepAllMediaOnDevice(bool value) async {
    _failIfConfigured();
    keepAllMediaOnDeviceWrites.add(value);
    emit(_latest.copyWith(keepAllMediaOnDevice: value));
  }

  @override
  Future<void> setAllowMobileDataForMedia(bool value) async {
    _failIfConfigured();
    allowMobileDataForMediaWrites.add(value);
    emit(_latest.copyWith(allowMobileDataForMedia: value));
  }

  @override
  Future<void> setCheckForUpdatesAutomatically(bool value) async {
    _failIfConfigured();
    checkForUpdatesAutomaticallyWrites.add(value);
    emit(_latest.copyWith(checkForUpdatesAutomatically: value));
  }

  @override
  Future<bool> hasStoredValues() async => storedValues;

  @override
  Future<int> meadowKey() async {
    if (failMeadowKey) {
      throw StateError('The meadow key could not be saved.');
    }
    return _meadowKey;
  }

  @override
  Future<Map<int, int>> yearLands() async =>
      Map<int, int>.unmodifiable(_yearLands);

  @override
  Future<void> setYearLand(int year, int seed) async {
    _failIfConfigured();
    yearLandWrites.add((year: year, seed: seed));
    _yearLands[year] = seed;
  }

  @override
  Future<Set<int>> meadowReplayedYears() async =>
      Set<int>.unmodifiable(_replayedYears);

  @override
  Future<void> setMeadowReplayed(int year) async {
    _failIfConfigured();
    meadowReplayedWrites.add(year);
    _replayedYears.add(year);
  }

  void _failIfConfigured() {
    final Object? error = writeError;
    if (error != null) {
      throw error;
    }
  }
}
