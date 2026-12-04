/// Application-wide constants: identity, endpoints and storage keys.
class AppConstants {
  AppConstants._();

  static const String appNameAr = 'العوني';
  static const String appNameEn = 'ALOUNI ISLAMIC';
  static const String version = '1.0.0';

  // Remote services (all HTTPS). Every one of them is optional: the app keeps
  // working offline with bundled data, local calculation and local caches.
  static const String aladhanBase = 'https://api.aladhan.com/v1';
  static const String everyAyahBase = 'https://everyayah.com/data';
  static const String quranComApi = 'https://api.quran.com/api/v4';
  static const String hadithCdn =
      'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions';
  static const String mp3QuranRadios = 'https://www.mp3quran.net/api/v3/radios';
  static const String overpassApi = 'https://overpass-api.de/api/interpreter';
  static const String nominatimSearch =
      'https://nominatim.openstreetmap.org/search';

  static const String userAgent =
      'ALOUNI-ISLAMIC/1.0 (open-source Flutter app)';

  // Notification channels (versioned because Android channels are immutable).
  static const String channelAdhan = 'alouni_prayer_adhan_v1';
  static const String channelShort = 'alouni_prayer_short_v1';
  static const String channelSilent = 'alouni_prayer_silent_v1';
  static const String channelReminder = 'alouni_prayer_reminder_v1';
  static const String channelPersistent = 'alouni_prayer_persistent_v1';
  static const String channelPersonal = 'alouni_personal_v1';
}

/// SharedPreferences keys (simple settings only; structured data lives in
/// SQLite, see AppDatabase).
class PrefKeys {
  PrefKeys._();

  static const themeMode = 'theme_mode';
  static const locale = 'locale';
  static const textScale = 'text_scale';
  static const quranFontSize = 'quran_font_size';
  static const showTranslation = 'show_translation';
  static const tafsirEdition = 'tafsir_edition';

  static const prayerSettings = 'prayer_settings_v1';
  static const activeLocation = 'active_location_v1';
  static const notificationPrefs = 'notification_prefs_v1';
  static const scheduleStatus = 'schedule_status_v1';
  static const lastDeviceTimezone = 'last_device_tz';

  static const allowOnlinePrayer = 'allow_online_prayer';
  static const allowOnlineContent = 'allow_online_content';
  static const smartTravel = 'smart_travel';
  static const adhanFileInstalled = 'adhan_file_installed';

  static const quranLastPosition = 'quran_last_position';
  static const quranReciter = 'quran_reciter';
  static const quranQuality = 'quran_quality';
  static const quranSpeed = 'quran_speed';
  static const quranLastPlayback = 'quran_last_playback';
  static const bismillahFirst = 'bismillah_first';

  static const lastRadio = 'last_radio';
  static const recordingConsent = 'recording_consent';
  static const importedBooks = 'imported_books';
  static const pathProgress = 'reading_path_progress';
  static const recentSearches = 'recent_searches';
  static const worshipGoals = 'worship_goals';
  static const lastDataUpdate = 'last_data_update';

  static const aiBaseUrl = 'ai_base_url';
  static const aiModel = 'ai_model';
  static const aiKey = 'ai_key';
  static const aiRemoteEnabled = 'ai_remote_enabled';
}
