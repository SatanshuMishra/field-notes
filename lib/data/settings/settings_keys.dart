abstract final class SettingsKeys {
  static const String reminderEnabled = 'reminder_enabled';
  static const String reminderTime = 'reminder_time';
  static const String reminderSchedule = 'reminder_schedule';
  static const String soundEnabled = 'sound_enabled';
  static const String textSize = 'text_size';
  static const String weekStart = 'week_start';
  static const String spellCheck = 'spell_check';
  static const String notificationPermissionAsked =
      'notification_permission_asked';
  static const String reflectionPrompts = 'reflection_prompts';
  static const String onboardingStatus = 'onboarding_status';
  static const String appearance = 'appearance';
  static const String meadowKey = 'meadow_key';
  static const String sidebarCollapsed = 'sidebar_collapsed';
  static const String meadowPausesWhenInactive = 'meadow_pauses_when_inactive';
  static const String meadowSeasonPick = 'meadow_season_pick';
  static const String keepAllMediaOnDevice = 'keep_all_media_on_device';
  static const String allowMobileDataForMedia = 'allow_mobile_data_for_media';
  static const String checkForUpdatesAutomatically =
      'check_for_updates_automatically';
  static const String audioInputId = 'audio_input_id';
  static const String inputProfile = 'input_profile';
  static const String inputVolume = 'input_volume';
  static const String audioOutputId = 'audio_output_id';
  static const String outputVolume = 'output_volume';
  static const String updateRecordPrefix = 'update_';
  static const String updateLastCheckedAt = 'update_last_checked_at';
  static const String updateLastAvailable = 'update_last_available';
  static const String updateLastSeenVersion = 'update_last_seen_version';
  static const String reminderLedger = 'reminder_ledger';
  static const String meadowLandPrefix = 'meadow_land_';
  static const String meadowReplayedPrefix = 'meadow_replayed_';

  static const Set<String> deviceIdentifierKeys = <String>{
    audioInputId,
    audioOutputId,
  };

  static String meadowLandKey(int year) => '$meadowLandPrefix$year';

  static String meadowReplayedKey(int year) => '$meadowReplayedPrefix$year';

  static int? meadowLandYear(String key) =>
      _yearAfter(key, meadowLandPrefix, meadowLandKey);

  static int? meadowReplayedYear(String key) =>
      _yearAfter(key, meadowReplayedPrefix, meadowReplayedKey);

  static int? _yearAfter(
    String key,
    String prefix,
    String Function(int year) keyFor,
  ) {
    if (!key.startsWith(prefix)) {
      return null;
    }
    final int? year = int.tryParse(key.substring(prefix.length));
    return year != null && keyFor(year) == key ? year : null;
  }

  static bool isUpdateRecordKey(String key) =>
      key.startsWith(updateRecordPrefix);

  static bool isDeviceRecordKey(String key) =>
      isUpdateRecordKey(key) || key == reminderLedger;

  static bool isExportedKey(String key) =>
      !isDeviceRecordKey(key) && !deviceIdentifierKeys.contains(key);
}
