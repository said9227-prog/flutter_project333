# العوني — ALOUNI ISLAMIC

A native Flutter (Dart, Material 3) Islamic application: global prayer times, Quran text and audio, Islamic radio with stream recording, a licensed-aware library, hadith, adhkar, Qibla, mosques, Hijri calendar, Ramadan, Hajj/Umrah guides, worship tracking, search and a source-citing assistant. Arabic (RTL) and English (LTR), light/dark/system themes, offline-first.

> **Status (honest summary).** The source compiles cleanly: `flutter analyze` reports no issues and `flutter test` passes (44 tests) on Flutter 3.50.1 / Dart 3.14. **No APK has been built from this source yet.** The APK is produced by the GitHub Actions workflow. Features that need Android hardware (exact alarms, background audio, compass, GPS) were written against the plugins' documented APIs but have not been exercised on a physical device.

## Required Flutter version

Flutter **stable** with Dart `>=3.9`. Verified with Flutter 3.50.1. `material_ui` / `cupertino_ui` (the decoupled Material/Cupertino libraries introduced in Flutter 3.47) are used instead of `package:flutter/material.dart`, so older Flutter versions are not supported.

## Architecture

```
lib/
  main.dart                      entry point, background-audio init
  app/                           app.dart, app_router.dart, app_theme.dart,
                                 app_localization.dart, app_services.dart (composition root),
                                 app_features.dart (feature registry)
  core/
    constants/ errors/ network/ permissions/ services/ storage/ utilities/ widgets/
  features/<feature>/            one folder per product area (see list below)
assets/
  data/ quran/ translations/ books/   bundled content with source metadata
  fonts/ icons/ images/ audio/        Tajawal + Amiri Quran (OFL), icon, Adhan instructions
test/                            unit + widget tests
tool/                            build_data_assets.py, configure_android.py
.github/workflows/android-build.yml
```

Clean-architecture style where it pays off: prayer times and Quran have separate domain / data / presentation layers; other features keep a controller + screen. State management is `provider` + `ChangeNotifier`. A single shared audio player (`PlaybackService`) serves Quran, radio and recordings.

### Dependencies (all from pub.dev)

| Purpose | Package |
|---|---|
| State | `provider` |
| Storage | `sqflite` (SQLite, versioned migrations in `app_database.dart`), `shared_preferences` (simple settings), `path_provider` |
| Prayer engine | `adhan_dart` (+ `timezone`, `flutter_timezone`) |
| Location / sensors | `geolocator`, `flutter_compass`, `permission_handler` |
| Notifications | `flutter_local_notifications` |
| Audio | `just_audio`, `just_audio_background` |
| Network / sharing | `http`, `share_plus`, `url_launcher` |
| Calendar | `hijri` |
| UI | `material_ui`, `cupertino_ui`, `intl` |

## Features and where they live

| Area | Folder | Notes |
|---|---|---|
| Daily Islamic Center (home) | `features/home` | next prayer, Hijri date, Quran, dhikr, goals, radio, all shortcuts |
| Prayer times | `features/prayer_times` | engine, AlAdhan client, accuracy system, settings, locations, travel, calculator |
| Prayer alerts | `features/prayer_notifications` | Adhan/short/silent, reminders, persistent notification, Suhoor |
| Battery & reliability | `features/battery_optimization` | permission/channel/schedule status, OEM guidance, tests |
| Quran | `features/quran`, `quran_tafsir`, `quran_tajweed`, `quran_memorization` | surah/juz/hizb/page, bookmarks, history, search, translation, tafsir, word meanings, tajweed |
| Quran audio | `features/quran_audio` | per-ayah audio, repeat modes, speed, quality, downloads |
| Radio | `features/islamic_radio`, `radio_recordings` | live streams, reconnect, sleep timer, stream recording |
| Library | `features/islamic_library`, `book_reader`, `reading_paths` | 38 catalogued books, reader, guided paths |
| Hadith | `features/hadith`, `hadith_search` | Nawawi 40 bundled; six collections + Muwatta online/downloadable |
| Adhkar / Tasbeeh | `features/adhkar`, `tasbeeh` | counters, targets, statistics, no vibration |
| Qibla / Mosques | `features/qibla`, `mosques` | offline bearing, compass, OSM mosques, Mosque Mode |
| Calendar / Ramadan / Fasting / Zakat | `hijri_calendar`, `ramadan`, `fasting`, `zakat` | calculated dates clearly labelled |
| Hajj / Umrah | `features/hajj`, `umrah` | step checklists, miqats, verified duas, maps |
| Knowledge | `fiqh`, `aqeedah`, `seerah`, `islamic_history`, `islamic_knowledge` | topics with recognised differences, prophets, Names of Allah, knowledge map |
| AI & search | `features/islamic_ai`, `universal_search` | retrieval-first, always cited |
| Worship tracking | `worship_tracker`, `daily_worship` | private, local, weekly/monthly reports |
| Settings / privacy / trust | `features/settings`, `privacy` (in `settings`), Trust Center | data deletion, sources and licences |

## Prayer-time calculation

* **Engine selection.** `adhan_dart` 2.0.2 (maintained Dart port of Adhan, MIT, solar-position based, 23 regional methods, high-latitude rules, polar-circle resolution, null-safe). The older `adhan` package is capped at `sdk <3.0.0` and cannot resolve on modern SDKs; `prayers_time_plus`-style alternatives were not adopted because they lack the same method coverage/maintenance.
* **Fully offline.** Times are computed from latitude/longitude/date with the IANA time-zone database bundled in `timezone` (daylight-saving aware). The saved location, settings and next 7 days of alarms need no internet.
* **Methods:** Umm al-Qura, MWL, Egyptian, Karachi, ISNA, Dubai, Kuwait, Qatar, Gulf, Singapore, Indonesia, Türkiye, Moonsighting Committee, Tehran, Jafari, France, Russia, Jordan, Morocco, Algeria, Tunisia, Portugal, custom angles. Asr: standard or Hanafi. Manual minute adjustments per prayer. The selected method is shown on screen and never changed automatically.
* **High latitudes:** automatic (one-seventh above 48°, middle of the night otherwise), or user-chosen middle / one-seventh / angle-based; optional Aqrab al-Balad / Aqrab al-Yaum. Results that are out of order are flagged invalid with a warning instead of showing invented times.
* **Elevation** is stored/displayed but not applied to sunrise/sunset (most authorities publish sea-level timetables).
* **ALOUNI Prayer Accuracy System** (`prayer_accuracy_system.dart`): local result + optional AlAdhan comparison; reports per-prayer differences (≤2 min match, ≤5 minor, >5 significant), time-zone mismatch, unmapped methods and invalid coordinates; keeps a diagnostics log. Online data **never replaces** the local result; the user may optionally apply the differences as manual adjustments.
* Time zones for manually chosen places: pick from the full IANA list or press "Detect online" (AlAdhan metadata). There is no offline coordinate→zone database.

## Notifications and Android permissions

`NotificationEngine` schedules the next 7 days with `zonedSchedule` using `exactAllowWhileIdle` when the exact-alarm permission is granted (fallback: `inexactAllowWhileIdle`). It re-plans on launch, resume, location/time-zone/settings changes and permission changes. After reboot or app update the plugin's boot receiver re-registers pending alarms. No periodic timers, background service, wake locks or polling are used.

Permissions added by `tool/configure_android.py`: `INTERNET`, `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`, `WAKE_LOCK`, `ACCESS_COARSE/FINE_LOCATION`, `FOREGROUND_SERVICE(+_MEDIA_PLAYBACK)`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` (optional request only). There is no microphone, camera or contacts permission.

**No 100% guarantee.** Manufacturers (Xiaomi, Huawei, Samsung, OPPO, …) can still delay or kill alarms. The *Reliability & battery* screen shows the real state (permissions, channels, scheduled/pending alarms), offers a "test in 1 minute" check and per-brand instructions. Disabling all battery restrictions is never forced. The persistent "next prayer" notification is informational and does **not** guarantee Adhan delivery.

**Adhan audio is not bundled** (copyright). To enable it, put a licensed `adhan.mp3` (ideally ≤ 30 s) in `assets/audio/` before the CI build; `configure_android.py` copies it to `res/raw/adhan.mp3`, then enable "Adhan audio file is installed" in *Prayer alerts*. Without it the short notification is used.

## Battery optimisation

One-shot GPS fixes only, no polling, lazy loading, optional downloads, a single audio player created on demand, no permanent wake locks, UI tickers that run only while visible. Smart Travel uses the last known position plus the device time zone (no GPS wake-up).

## Quran data sources

Bundled (unmodified, count-verified at build by `tool/build_data_assets.py`): Quran Uthmani text (Tanzil via api.alquran.cloud, 114 surahs / 6,236 ayahs with page/juz/hizb metadata), Saheeh International translation, Tafsir Al-Muyassar and Tafsir Al-Jalalayn. The Quran text is never generated or edited; the leading Bismillah that the source embeds in ayah 1 is separated **at display time only**. Online (optional, cached): word-by-word meanings and tajweed markup (Quran.com API v4), audio (EveryAyah, one MP3 per ayah). Licences, URLs and verification status of every source are in `assets/data/sources.json` and shown in the Trust Center. Other tafsirs listed in the library (Ibn Kathir, Qurtubi, Tabari, Saadi) are **metadata only** — not bundled.

Evaluated and not bundled: Quran Android (GPL-3.0 app, page images), Quran Foundation content APIs (require OAuth credentials — add them if you want their full dataset), Quran Tajweed Engine (not packaged). Audio is streamed, not redistributed.

## Radio configuration

Stations: `assets/data/radio_stations.json` (17 stations; each URL returned HTTP 200 `audio/mpeg` on `verified_on`) plus the live mp3quran.net list (177 reciter radios) loaded on demand. Add a station by appending an entry (`id`, `ar`, `en`, `category`, `url`, `source`, optional `variants` for quality choices). Streams can change or stop; errors are shown and retried with exponential back-off (max 6 tries).

## Recording configuration

Recording downloads **the station's digital stream itself** (never the microphone) with `package:http`, saving MP3/AAC/Ogg bytes to app-private storage. HLS/DASH playlists and DRM are rejected with a clear message; recording does not work with every format. Pause discards incoming bytes while paused (the live stream continues). A persistent indicator and a one-time consent dialog are shown; capped at 4 hours per file. Recording is for personal use within copyright and the station's policy. Android may stop a recording if the process is killed while the app is in the background without active playback.

## Book licensing

`assets/books/books_catalog.json` holds structured metadata (id, title, author, category, level, language, description, source, publisher/edition/pages = null when edition-dependent, licence, availability, format). Only texts with a clear basis are readable in-app: the Forty Hadith (Nawawi) and Tafsir Al-Jalalayn. Modern works (e.g. Fiqh al-Sunnah, Ar-Raheeq al-Makhtum, Tafsir al-Saadi) are metadata only. Users may import a licensed **plain-text** book from an https link. PDF/EPUB rendering is **not** implemented (future work).

## GitHub Actions build and APK download

1. Upload the contents of this folder to a GitHub repository (keep `.github/`).
2. Repository → **Actions → Android Build → Run workflow**.
3. When it finishes, open the run and download the **alouni-islamic-apk** artifact (`app-release.apk`) and **alouni-islamic-build-logs** (Flutter/Java versions, dependency resolution, analysis, tests, Gradle output).

The workflow: Java 17 (Temurin), Flutter stable, `flutter create --platforms=android .` if `android/` is missing, `tool/configure_android.py`, `flutter pub get`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, Android configuration validation, `flutter build apk --release`, APK existence check, artifact upload. Nothing is disabled or suppressed, minSdk is not raised artificially, and AAR metadata checks stay on. The APK is signed with the debug key (fine for sideloading, not for Play Store — add your own signing config for that).

## Known limitations

* No APK was built or run on a device by the author; device-only behaviour is untested.
* Map views are external (Google Maps / any maps app via `url_launcher`) or relative "radar" drawings; no embedded tile map.
* PDF/EPUB readers, embedded word-by-word audio, per-word tajweed offline data and per-ayah Quran translations other than English are not included.
* Hadith gradings are shown only when the dataset supplies them (many editions have none).
* Islamic AI is retrieval-first; the optional language-model mode needs your own OpenAI-compatible endpoint and key (stored unencrypted on the device).
* Mosque data comes from OpenStreetMap and may be incomplete; prayer times of individual mosques are not available.
* Content summaries (fiqh, seerah, Hajj/Umrah …) are educational and should be reviewed by a qualified scholar before public release.

## Future development

PDF/EPUB reader, embedded map, per-reciter timing files for word-level highlighting, Drift-based typed queries, more locales, home-screen widgets, Play-Store signing and localisation of the Quran translations.
