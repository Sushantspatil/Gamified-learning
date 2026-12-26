class StorageKeys {
  StorageKeys._();

  static const String currentUserId = 'current_user_id';
  static const String authToken = 'auth_token';
  static const String refreshToken = 'refresh_token';
  static const String selectedLearningPathId = 'selected_learning_path_id';
  static const String themePreference = 'theme';
  static const String sfxEnabled = 'settings_sfx_enabled';
  static const String musicEnabled = 'settings_music_enabled';

  /// The app version the player put off with "Later", and when.
  static const String updateSnoozedVersion = 'app_update_snoozed_version';
  static const String updateSnoozedAt = 'app_update_snoozed_at';

  static String profileForUser(String userId) => 'profile_$userId';

  /// The last profile the server sent, kept so a failed request at launch
  /// does not look like "no profile".
  static String profileCacheForUser(String userId) => 'profile_cache_$userId';
}
