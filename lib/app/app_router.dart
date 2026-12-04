import 'package:material_ui/material_ui.dart';

import '../features/adhkar/adhkar_screen.dart';
import '../features/aqeedah/aqeedah_screen.dart';
import '../features/battery_optimization/reliability_screen.dart';
import '../features/daily_worship/daily_worship_screen.dart';
import '../features/fasting/fasting_screen.dart';
import '../features/fiqh/fiqh_screen.dart';
import '../features/hadith/hadith_screens.dart';
import '../features/hajj/hajj_screen.dart';
import '../features/hijri_calendar/hijri_calendar_screen.dart';
import '../features/islamic_ai/islamic_ai_screen.dart';
import '../features/islamic_history/islamic_history_screen.dart';
import '../features/islamic_knowledge/knowledge_screens.dart';
import '../features/islamic_knowledge/prophets_screen.dart';
import '../features/islamic_library/library_screen.dart';
import '../features/islamic_radio/radio_screen.dart';
import '../features/mosques/mosque_mode_screen.dart';
import '../features/mosques/mosques_screen.dart';
import '../features/prayer_notifications/notification_settings_screen.dart';
import '../features/prayer_times/presentation/locations_screen.dart';
import '../features/prayer_times/presentation/prayer_accuracy_screen.dart';
import '../features/prayer_times/presentation/prayer_settings_screen.dart';
import '../features/prayer_times/presentation/prayer_times_screen.dart';
import '../features/prayer_times/presentation/travel_screen.dart';
import '../features/qibla/qibla_screen.dart';
import '../features/quran/presentation/quran_home_screen.dart';
import '../features/quran_audio/quran_player_screen.dart';
import '../features/quran_memorization/memorization_screen.dart';
import '../features/quran_tajweed/tajweed_screen.dart';
import '../features/radio_recordings/recordings_screen.dart';
import '../features/ramadan/ramadan_screen.dart';
import '../features/seerah/seerah_screen.dart';
import '../features/settings/settings_screens.dart';
import '../features/tasbeeh/tasbeeh_screen.dart';
import '../features/umrah/umrah_screen.dart';
import '../features/universal_search/universal_search.dart';
import '../features/worship_tracker/worship_tracker_screen.dart';
import '../features/zakat/zakat_screen.dart';

/// Named routes of every feature screen.
class Routes {
  Routes._();

  static const prayerTimes = '/prayer-times';
  static const prayerSettings = '/prayer-settings';
  static const locations = '/locations';
  static const prayerAccuracy = '/prayer-accuracy';
  static const prayerNotifications = '/prayer-notifications';
  static const reliability = '/reliability';
  static const calculator = '/prayer-calculator';
  static const travel = '/travel';
  static const qibla = '/qibla';
  static const mosques = '/mosques';
  static const mosqueMode = '/mosque-mode';
  static const quran = '/quran';
  static const quranPlayer = '/quran-player';
  static const memorization = '/memorization';
  static const tajweed = '/tajweed';
  static const radio = '/radio';
  static const recordings = '/recordings';
  static const library = '/library';
  static const readingPaths = '/reading-paths';
  static const knowledgeMap = '/knowledge-map';
  static const hadith = '/hadith';
  static const adhkar = '/adhkar';
  static const tasbeeh = '/tasbeeh';
  static const hijri = '/hijri';
  static const ramadan = '/ramadan';
  static const fasting = '/fasting';
  static const zakat = '/zakat';
  static const hajj = '/hajj';
  static const umrah = '/umrah';
  static const fiqh = '/fiqh';
  static const aqeedah = '/aqeedah';
  static const seerah = '/seerah';
  static const history = '/history';
  static const prophets = '/prophets';
  static const names = '/names';
  static const ai = '/ai';
  static const search = '/search';
  static const tracker = '/tracker';
  static const dailyWorship = '/daily-worship';
  static const settings = '/settings';
  static const privacy = '/privacy';
  static const trust = '/trust';
}

class AppRouter {
  AppRouter._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static final Map<String, WidgetBuilder> _builders = {
    Routes.prayerTimes: (_) => const PrayerTimesScreen(),
    Routes.prayerSettings: (_) => const PrayerSettingsScreen(),
    Routes.locations: (_) => const LocationsScreen(),
    Routes.prayerAccuracy: (_) => const PrayerAccuracyScreen(),
    Routes.prayerNotifications: (_) => const NotificationSettingsScreen(),
    Routes.reliability: (_) => const ReliabilityScreen(),
    Routes.calculator: (_) => const PrayerCalculatorScreen(),
    Routes.travel: (_) => const TravelScreen(),
    Routes.qibla: (_) => const QiblaScreen(),
    Routes.mosques: (_) => const MosquesScreen(),
    Routes.mosqueMode: (_) => const MosqueModeScreen(),
    Routes.quran: (_) => const QuranHomeScreen(),
    Routes.quranPlayer: (_) => const QuranPlayerScreen(),
    Routes.memorization: (_) => const MemorizationScreen(),
    Routes.tajweed: (_) => const TajweedScreen(),
    Routes.radio: (_) => const RadioScreen(),
    Routes.recordings: (_) => const RecordingsScreen(),
    Routes.library: (_) => const LibraryScreen(),
    Routes.readingPaths: (_) => const ReadingPathsScreen(),
    Routes.knowledgeMap: (_) => const KnowledgeMapScreen(),
    Routes.hadith: (_) => const HadithHomeScreen(),
    Routes.adhkar: (_) => const AdhkarScreen(),
    Routes.tasbeeh: (_) => const TasbeehScreen(),
    Routes.hijri: (_) => const HijriCalendarScreen(),
    Routes.ramadan: (_) => const RamadanScreen(),
    Routes.fasting: (_) => const FastingScreen(),
    Routes.zakat: (_) => const ZakatScreen(),
    Routes.hajj: (_) => const HajjScreen(),
    Routes.umrah: (_) => const UmrahScreen(),
    Routes.fiqh: (_) => const FiqhScreen(),
    Routes.aqeedah: (_) => const AqeedahScreen(),
    Routes.seerah: (_) => const SeerahScreen(),
    Routes.history: (_) => const IslamicHistoryScreen(),
    Routes.prophets: (_) => const ProphetsScreen(),
    Routes.names: (_) => const NamesScreen(),
    Routes.ai: (_) => const IslamicAiScreen(),
    Routes.search: (_) => const UniversalSearchScreen(),
    Routes.tracker: (_) => const WorshipTrackerScreen(),
    Routes.dailyWorship: (_) => const DailyWorshipScreen(),
    Routes.settings: (_) => const SettingsScreen(),
    Routes.privacy: (_) => const PrivacyScreen(),
    Routes.trust: (_) => const TrustCenterScreen(),
  };

  static bool isKnown(String? name) => _builders.containsKey(name);

  static Route<dynamic>? generate(RouteSettings settings) {
    final builder = _builders[settings.name];
    if (builder == null) return null;
    return MaterialPageRoute<void>(builder: builder, settings: settings);
  }
}
