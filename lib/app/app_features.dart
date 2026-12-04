import 'package:material_ui/material_ui.dart';

import 'app_router.dart';

enum FeatureGroup { worship, quran, discover, more }

/// Single registry of every feature, used by the home screen and the tab hubs
/// so nothing in the app is unreachable.
class AppFeature {
  const AppFeature(this.route, this.ar, this.en, this.icon, this.group);
  final String route;
  final String ar;
  final String en;
  final IconData icon;
  final FeatureGroup group;
}

const List<AppFeature> appFeatures = [
  // Worship (العبادات)
  AppFeature(
    Routes.prayerTimes,
    'مواقيت الصلاة',
    'Prayer times',
    Icons.access_time,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.prayerNotifications,
    'تنبيهات الصلاة',
    'Prayer alerts',
    Icons.notifications_active_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.qibla,
    'القبلة',
    'Qibla',
    Icons.explore_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.adhkar,
    'الأذكار',
    'Adhkar',
    Icons.auto_awesome_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.tasbeeh,
    'المسبحة',
    'Tasbeeh',
    Icons.radio_button_checked,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.dailyWorship,
    'عبادات اليوم',
    "Today's worship",
    Icons.checklist,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.tracker,
    'متابعة العبادات',
    'Worship tracker',
    Icons.bar_chart,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.fasting,
    'تقويم الصيام',
    'Fasting calendar',
    Icons.no_food_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.ramadan,
    'رمضان',
    'Ramadan',
    Icons.nightlight_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.zakat,
    'حاسبة الزكاة',
    'Zakat calculator',
    Icons.calculate_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.hajj,
    'الحج',
    'Hajj',
    Icons.temple_hindu_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.umrah,
    'العمرة',
    'Umrah',
    Icons.mosque_outlined,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.travel,
    'وضع السفر',
    'Travel mode',
    Icons.flight_takeoff,
    FeatureGroup.worship,
  ),
  AppFeature(
    Routes.mosqueMode,
    'وضع المسجد',
    'Mosque mode',
    Icons.volume_off_outlined,
    FeatureGroup.worship,
  ),
  // Quran
  AppFeature(
    Routes.quran,
    'المصحف',
    'Mushaf',
    Icons.menu_book,
    FeatureGroup.quran,
  ),
  AppFeature(
    Routes.quranPlayer,
    'تلاوة القرآن',
    'Quran audio',
    Icons.headphones,
    FeatureGroup.quran,
  ),
  AppFeature(
    Routes.memorization,
    'الحفظ',
    'Memorization',
    Icons.psychology_outlined,
    FeatureGroup.quran,
  ),
  AppFeature(
    Routes.tajweed,
    'التجويد',
    'Tajweed',
    Icons.palette_outlined,
    FeatureGroup.quran,
  ),
  // Discover (اكتشف)
  AppFeature(
    Routes.radio,
    'إذاعة العوني',
    'ALOUNI Radio',
    Icons.radio,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.library,
    'المكتبة',
    'Library',
    Icons.local_library_outlined,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.hadith,
    'الحديث',
    'Hadith',
    Icons.format_quote,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.fiqh,
    'الفقه',
    'Fiqh',
    Icons.balance,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.aqeedah,
    'العقيدة',
    'Aqeedah',
    Icons.lightbulb_outline,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.seerah,
    'السيرة',
    'Seerah',
    Icons.auto_stories,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.history,
    'التاريخ الإسلامي',
    'Islamic history',
    Icons.history_edu,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.prophets,
    'قصص الأنبياء',
    'Prophets',
    Icons.menu_book_outlined,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.names,
    'أسماء الله الحسنى',
    'Names of Allah',
    Icons.star_outline,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.readingPaths,
    'مسارات القراءة',
    'Reading paths',
    Icons.route,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.knowledgeMap,
    'خريطة المعرفة',
    'Knowledge map',
    Icons.account_tree_outlined,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.mosques,
    'المساجد',
    'Mosques',
    Icons.place_outlined,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.search,
    'البحث الشامل',
    'Universal search',
    Icons.search,
    FeatureGroup.discover,
  ),
  AppFeature(
    Routes.ai,
    'المساعد الإسلامي',
    'Islamic AI',
    Icons.psychology_alt_outlined,
    FeatureGroup.discover,
  ),
  // More (المزيد)
  AppFeature(
    Routes.hijri,
    'التقويم الهجري',
    'Hijri calendar',
    Icons.calendar_month,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.recordings,
    'تسجيلات الإذاعة',
    'Radio recordings',
    Icons.library_music_outlined,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.reliability,
    'الموثوقية والبطارية',
    'Reliability & battery',
    Icons.battery_saver,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.prayerAccuracy,
    'دقة المواقيت',
    'Prayer accuracy',
    Icons.fact_check_outlined,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.locations,
    'الموقع',
    'Location',
    Icons.my_location,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.prayerSettings,
    'إعدادات الحساب',
    'Calculation settings',
    Icons.tune,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.calculator,
    'حاسبة المواقيت',
    'Prayer calculator',
    Icons.calculate,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.settings,
    'الإعدادات',
    'Settings',
    Icons.settings_outlined,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.privacy,
    'الخصوصية',
    'Privacy',
    Icons.privacy_tip_outlined,
    FeatureGroup.more,
  ),
  AppFeature(
    Routes.trust,
    'مركز الثقة',
    'Trust center',
    Icons.verified_user_outlined,
    FeatureGroup.more,
  ),
];
