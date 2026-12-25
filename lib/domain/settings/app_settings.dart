import 'appearance.dart';
import 'input_profile.dart';
import 'onboarding_status.dart';
import 'reminder_schedule.dart';
import 'reminder_time.dart';
import 'season_pick.dart';
import 'text_size.dart';
import 'week_start.dart';

class AppSettings {
  const AppSettings({
    required this.reminderEnabled,
    required this.reminderTime,
    required this.soundEnabled,
    required this.textSize,
    required this.weekStart,
    required this.spellCheckEnabled,
    required this.notificationPermissionAsked,
    required this.reflectionPromptsEnabled,
    required this.onboardingStatus,
    required this.appearance,
    this.reminderSchedule = ReminderSchedule.evenings,
    this.sidebarCollapsed = false,
    this.meadowPausesWhenInactive = true,
    this.meadowSeasonPick = SeasonPick.followsYear,
    this.keepAllMediaOnDevice = false,
    this.allowMobileDataForMedia = false,
    this.checkForUpdatesAutomatically = true,
    this.audioInputId,
    this.inputProfile = InputProfile.studio,
    this.inputVolume = 100,
    this.audioOutputId,
    this.outputVolume = 100,
  });

  static const AppSettings defaults = AppSettings(
    reminderEnabled: true,
    reminderTime: ReminderTime.defaultTime,
    reminderSchedule: ReminderSchedule.evenings,
    soundEnabled: true,
    textSize: TextSize.medium,
    weekStart: WeekStart.sunday,
    spellCheckEnabled: false,
    notificationPermissionAsked: false,
    reflectionPromptsEnabled: false,
    onboardingStatus: null,
    appearance: Appearance.light,
    sidebarCollapsed: false,
    meadowPausesWhenInactive: true,
    meadowSeasonPick: SeasonPick.followsYear,
    keepAllMediaOnDevice: false,
    allowMobileDataForMedia: false,
    checkForUpdatesAutomatically: true,
    audioInputId: null,
    inputProfile: InputProfile.studio,
    inputVolume: 100,
    audioOutputId: null,
    outputVolume: 100,
  );

  final bool reminderEnabled;
  final ReminderTime reminderTime;
  final ReminderSchedule reminderSchedule;
  final bool soundEnabled;
  final TextSize textSize;
  final WeekStart weekStart;
  final bool spellCheckEnabled;
  final bool notificationPermissionAsked;
  final bool reflectionPromptsEnabled;
  final OnboardingStatus? onboardingStatus;
  final Appearance appearance;
  final bool sidebarCollapsed;
  final bool meadowPausesWhenInactive;
  final SeasonPick meadowSeasonPick;
  final bool keepAllMediaOnDevice;
  final bool allowMobileDataForMedia;
  final bool checkForUpdatesAutomatically;
  final String? audioInputId;
  final InputProfile inputProfile;
  final int inputVolume;
  final String? audioOutputId;
  final int outputVolume;

  AppSettings copyWith({
    bool? reminderEnabled,
    ReminderTime? reminderTime,
    ReminderSchedule? reminderSchedule,
    bool? soundEnabled,
    TextSize? textSize,
    WeekStart? weekStart,
    bool? spellCheckEnabled,
    bool? notificationPermissionAsked,
    bool? reflectionPromptsEnabled,
    OnboardingStatus? onboardingStatus,
    Appearance? appearance,
    bool? sidebarCollapsed,
    bool? meadowPausesWhenInactive,
    SeasonPick? meadowSeasonPick,
    bool? keepAllMediaOnDevice,
    bool? allowMobileDataForMedia,
    bool? checkForUpdatesAutomatically,
    String? audioInputId,
    bool clearAudioInputId = false,
    InputProfile? inputProfile,
    int? inputVolume,
    String? audioOutputId,
    bool clearAudioOutputId = false,
    int? outputVolume,
  }) {
    return AppSettings(
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderTime: reminderTime ?? this.reminderTime,
      reminderSchedule: reminderSchedule ?? this.reminderSchedule,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      textSize: textSize ?? this.textSize,
      weekStart: weekStart ?? this.weekStart,
      spellCheckEnabled: spellCheckEnabled ?? this.spellCheckEnabled,
      notificationPermissionAsked:
          notificationPermissionAsked ?? this.notificationPermissionAsked,
      reflectionPromptsEnabled:
          reflectionPromptsEnabled ?? this.reflectionPromptsEnabled,
      onboardingStatus: onboardingStatus ?? this.onboardingStatus,
      appearance: appearance ?? this.appearance,
      sidebarCollapsed: sidebarCollapsed ?? this.sidebarCollapsed,
      meadowPausesWhenInactive:
          meadowPausesWhenInactive ?? this.meadowPausesWhenInactive,
      meadowSeasonPick: meadowSeasonPick ?? this.meadowSeasonPick,
      keepAllMediaOnDevice: keepAllMediaOnDevice ?? this.keepAllMediaOnDevice,
      allowMobileDataForMedia:
          allowMobileDataForMedia ?? this.allowMobileDataForMedia,
      checkForUpdatesAutomatically:
          checkForUpdatesAutomatically ?? this.checkForUpdatesAutomatically,
      audioInputId: clearAudioInputId
          ? null
          : (audioInputId ?? this.audioInputId),
      inputProfile: inputProfile ?? this.inputProfile,
      inputVolume: inputVolume ?? this.inputVolume,
      audioOutputId: clearAudioOutputId
          ? null
          : (audioOutputId ?? this.audioOutputId),
      outputVolume: outputVolume ?? this.outputVolume,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          runtimeType == other.runtimeType &&
          reminderEnabled == other.reminderEnabled &&
          reminderTime == other.reminderTime &&
          reminderSchedule == other.reminderSchedule &&
          soundEnabled == other.soundEnabled &&
          textSize == other.textSize &&
          weekStart == other.weekStart &&
          spellCheckEnabled == other.spellCheckEnabled &&
          notificationPermissionAsked == other.notificationPermissionAsked &&
          reflectionPromptsEnabled == other.reflectionPromptsEnabled &&
          onboardingStatus == other.onboardingStatus &&
          appearance == other.appearance &&
          sidebarCollapsed == other.sidebarCollapsed &&
          meadowPausesWhenInactive == other.meadowPausesWhenInactive &&
          meadowSeasonPick == other.meadowSeasonPick &&
          keepAllMediaOnDevice == other.keepAllMediaOnDevice &&
          allowMobileDataForMedia == other.allowMobileDataForMedia &&
          checkForUpdatesAutomatically == other.checkForUpdatesAutomatically &&
          audioInputId == other.audioInputId &&
          inputProfile == other.inputProfile &&
          inputVolume == other.inputVolume &&
          audioOutputId == other.audioOutputId &&
          outputVolume == other.outputVolume;

  @override
  int get hashCode => Object.hashAll(<Object?>[
    reminderEnabled,
    reminderTime,
    reminderSchedule,
    soundEnabled,
    textSize,
    weekStart,
    spellCheckEnabled,
    notificationPermissionAsked,
    reflectionPromptsEnabled,
    onboardingStatus,
    appearance,
    sidebarCollapsed,
    meadowPausesWhenInactive,
    meadowSeasonPick,
    keepAllMediaOnDevice,
    allowMobileDataForMedia,
    checkForUpdatesAutomatically,
    audioInputId,
    inputProfile,
    inputVolume,
    audioOutputId,
    outputVolume,
  ]);

  @override
  String toString() =>
      'AppSettings(reminderEnabled: $reminderEnabled, '
      'reminderTime: $reminderTime, reminderSchedule: $reminderSchedule, '
      'soundEnabled: $soundEnabled, '
      'textSize: $textSize, weekStart: $weekStart, '
      'spellCheckEnabled: $spellCheckEnabled, '
      'notificationPermissionAsked: $notificationPermissionAsked, '
      'reflectionPromptsEnabled: $reflectionPromptsEnabled, '
      'onboardingStatus: $onboardingStatus, appearance: $appearance, '
      'sidebarCollapsed: $sidebarCollapsed, '
      'meadowPausesWhenInactive: $meadowPausesWhenInactive, '
      'meadowSeasonPick: $meadowSeasonPick, '
      'keepAllMediaOnDevice: $keepAllMediaOnDevice, '
      'allowMobileDataForMedia: $allowMobileDataForMedia, '
      'checkForUpdatesAutomatically: $checkForUpdatesAutomatically, '
      'audioInputId: $audioInputId, inputProfile: $inputProfile, '
      'inputVolume: $inputVolume, audioOutputId: $audioOutputId, '
      'outputVolume: $outputVolume)';
}
