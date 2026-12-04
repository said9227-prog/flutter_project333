import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../core/network/http_service.dart';
import '../core/permissions/permission_service.dart';
import '../core/services/asset_loader.dart';
import '../core/services/content_service.dart';
import '../core/services/location_service.dart';
import '../core/services/playback_service.dart';
import '../core/storage/app_database.dart';
import '../core/storage/prefs_store.dart';
import '../features/hadith/hadith_repository.dart';
import '../features/islamic_library/library_controller.dart';
import '../features/islamic_radio/radio_controller.dart';
import '../features/mosques/mosques_screen.dart';
import '../features/prayer_notifications/notification_engine.dart';
import '../features/prayer_times/data/aladhan_client.dart';
import '../features/prayer_times/data/local_prayer_engine.dart';
import '../features/prayer_times/data/prayer_accuracy_system.dart';
import '../features/prayer_times/presentation/prayer_controller.dart';
import '../features/quran/data/quran_repository.dart';
import '../features/quran/presentation/quran_controller.dart';
import '../features/quran_audio/audio_downloads.dart';
import '../features/quran_audio/quran_audio_controller.dart';
import '../features/radio_recordings/recording_controller.dart';
import '../features/radio_recordings/stream_recorder.dart';
import '../features/settings/settings_controller.dart';
import '../features/universal_search/universal_search.dart';
import 'app_router.dart';

/// Composition root: builds every service once and exposes them via Provider.
class AppServices {
  AppServices._({
    required this.prefs,
    required this.db,
    required this.http,
    required this.assets,
    required this.content,
    required this.settings,
    required this.playback,
    required this.quranRepository,
    required this.quran,
    required this.downloads,
    required this.quranAudio,
    required this.radio,
    required this.recorder,
    required this.recordings,
    required this.library,
    required this.hadith,
    required this.notifications,
    required this.prayer,
    required this.location,
    required this.aladhan,
    required this.search,
    required this.mosques,
  });

  final PrefsStore prefs;
  final AppDatabase db;
  final HttpService http;
  final AssetLoader assets;
  final ContentService content;
  final SettingsController settings;
  final PlaybackService playback;
  final QuranRepository quranRepository;
  final QuranController quran;
  final AudioDownloads downloads;
  final QuranAudioController quranAudio;
  final RadioController radio;
  final StreamRecorder recorder;
  final RecordingController recordings;
  final LibraryController library;
  final HadithRepository hadith;
  final NotificationEngine notifications;
  final PrayerController prayer;
  final LocationService location;
  final AladhanClient aladhan;
  final UniversalSearchService search;
  final MosqueService mosques;

  static Future<AppServices> create({
    PrefsStore? prefs,
    AppDatabase? db,
    HttpService? http,
    AssetLoader? assets,
  }) async {
    final p = prefs ?? await PrefsStore.open();
    final database = db ?? await AppDatabase.open();
    final net = http ?? HttpService();
    final loader = assets ?? AssetLoader();
    final content = ContentService(loader);
    final settings = SettingsController(p);
    final playback = PlaybackService();
    final quranRepo = QuranRepository(loader);
    final downloads = AudioDownloads(net);
    final notifications = NotificationEngine(p)..loadPrefs();
    final location = LocationService(net);
    final aladhan = AladhanClient(net);
    const engine = LocalPrayerEngine();
    final accuracy = PrayerAccuracySystem(engine, aladhan, database);
    final recorder = StreamRecorder(net);
    final hadith = HadithRepository(content, net);
    return AppServices._(
      prefs: p,
      db: database,
      http: net,
      assets: loader,
      content: content,
      settings: settings,
      playback: playback,
      quranRepository: quranRepo,
      quran: QuranController(quranRepo, database, p),
      downloads: downloads,
      quranAudio: QuranAudioController(
        playback,
        quranRepo,
        p,
        database,
        downloads,
      ),
      radio: RadioController(playback, loader, net, database, p),
      recorder: recorder,
      recordings: RecordingController(recorder, database, p, playback),
      library: LibraryController(content, database, p, net),
      hadith: hadith,
      notifications: notifications,
      prayer: PrayerController(
        prefs: p,
        db: database,
        engine: engine,
        accuracy: accuracy,
        notifications: notifications,
        locationService: location,
        settings: settings,
      ),
      location: location,
      aladhan: aladhan,
      search: UniversalSearchService(quranRepo, hadith, content),
      mosques: MosqueService(net),
    );
  }

  /// Loads data after the first frame so startup stays fast.
  Future<void> warmUp({bool platform = true}) async {
    if (platform) {
      await notifications.init(
        adhanInstalled: settings.adhanFileInstalled,
        onTap: (payload) {
          if (payload == 'settings' || payload == 'persistent') {
            AppRouter.navigatorKey.currentState?.pushNamed(
              Routes.prayerNotifications,
            );
          }
        },
      );
    }
    await Future.wait<void>([
      quran.init(),
      radio.init(),
      library.init(),
      recordings.load(),
      prayer.init(),
    ]);
  }

  List<SingleChildWidget> get providers => [
    Provider<PrefsStore>.value(value: prefs),
    Provider<AppDatabase>.value(value: db),
    Provider<HttpService>.value(value: http),
    Provider<ContentService>.value(value: content),
    Provider<LocationService>.value(value: location),
    Provider<AladhanClient>.value(value: aladhan),
    Provider<PermissionService>.value(value: PermissionService()),
    Provider<QuranRepository>.value(value: quranRepository),
    Provider<AudioDownloads>.value(value: downloads),
    Provider<HadithRepository>.value(value: hadith),
    Provider<UniversalSearchService>.value(value: search),
    Provider<MosqueService>.value(value: mosques),
    ChangeNotifierProvider<SettingsController>.value(value: settings),
    ChangeNotifierProvider<PlaybackService>.value(value: playback),
    ChangeNotifierProvider<QuranController>.value(value: quran),
    ChangeNotifierProvider<QuranAudioController>.value(value: quranAudio),
    ChangeNotifierProvider<RadioController>.value(value: radio),
    ChangeNotifierProvider<RecordingController>.value(value: recordings),
    ChangeNotifierProvider<LibraryController>.value(value: library),
    ChangeNotifierProvider<PrayerController>.value(value: prayer),
  ];

  @visibleForTesting
  Future<void> disposeForTest() async {
    await db.close();
  }
}
