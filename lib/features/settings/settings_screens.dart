import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/network/http_service.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/services/content_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import '../prayer_times/presentation/prayer_controller.dart';
import '../quran_audio/audio_downloads.dart';
import '../radio_recordings/recording_controller.dart';
import 'settings_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsController>();
    Widget link(IconData i, String ar, String en, String route) => ListTile(
      leading: Icon(i),
      title: Text(context.tr(ar, en)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.pushNamed(context, route),
    );
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('الإعدادات', 'Settings'))),
      body: PageList(
        children: [
          SectionHeader(context.tr('المظهر', 'Appearance')),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('السمة', 'Theme')),
                const SizedBox(height: 6),
                SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text(context.tr('النظام', 'System')),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(context.tr('فاتح', 'Light')),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(context.tr('داكن', 'Dark')),
                    ),
                  ],
                  selected: {s.themeMode},
                  onSelectionChanged: (v) => s.setThemeMode(v.first),
                ),
                const SizedBox(height: 16),
                Text(context.tr('اللغة', 'Language')),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: 'system',
                      label: Text(context.tr('النظام', 'System')),
                    ),
                    const ButtonSegment(value: 'ar', label: Text('العربية')),
                    const ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {s.localeCode},
                  onSelectionChanged: (v) => s.setLocaleCode(v.first),
                ),
                const SizedBox(height: 16),
                Text(
                  '${context.tr('حجم النص', 'Text size')}: ${(s.textScale * 100).round()}%',
                ),
                Slider(
                  min: 0.8,
                  max: 1.6,
                  divisions: 8,
                  value: s.textScale,
                  onChanged: s.setTextScale,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('تنسيق الوقت: 24 أو 12 ساعة', 'Time format: 24-hour or 12-hour')),
                  subtitle: Text(context.tr('إيقاف الخيار يعرض الوقت بنظام 12 ساعة مع ص/م.', 'Turn off to use the 12-hour clock with AM/PM.')),
                  value: s.use24h,
                  onChanged: s.setUse24h,
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('القرآن', 'Quran')),
          AppCard(
            child: Column(
              children: [
                Text(
                  '${context.tr('حجم خط المصحف', 'Quran font size')}: ${s.quranFontSize.round()}',
                ),
                Slider(
                  min: 20,
                  max: 48,
                  divisions: 14,
                  value: s.quranFontSize,
                  onChanged: s.setQuranFontSize,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr('إظهار الترجمة', 'Show translation')),
                  value: s.showTranslation,
                  onChanged: s.setShowTranslation,
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('الصلاة والتنبيهات', 'Prayer & alerts')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                link(
                  Icons.tune,
                  'إعدادات حساب المواقيت',
                  'Prayer calculation',
                  Routes.prayerSettings,
                ),
                link(
                  Icons.place_outlined,
                  'الموقع',
                  'Location',
                  Routes.locations,
                ),
                link(
                  Icons.notifications_active_outlined,
                  'تنبيهات الصلاة',
                  'Prayer alerts',
                  Routes.prayerNotifications,
                ),
                link(
                  Icons.battery_saver,
                  'الموثوقية والبطارية',
                  'Reliability & battery',
                  Routes.reliability,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.flight_takeoff),
                  title: Text(context.tr('السفر الذكي', 'Smart travel')),
                  subtitle: Text(
                    context.tr(
                      'عند فتح التطبيق: يستخدم آخر موقع معروف (بلا تشغيل GPS) ومنطقة الجهاز الزمنية لاكتشاف الانتقال وإعادة حساب المواقيت.',
                      'On app open: uses the last known position (no GPS wake-up) and device time zone to detect a trip and recalculate prayer times.',
                    ),
                  ),
                  value: s.smartTravel,
                  onChanged: s.setSmartTravel,
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('الخصوصية والمصادر', 'Privacy & sources')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                link(
                  Icons.privacy_tip_outlined,
                  'الخصوصية وحذف البيانات',
                  'Privacy & data deletion',
                  Routes.privacy,
                ),
                link(
                  Icons.verified_user_outlined,
                  'مركز الثقة',
                  'Trust center',
                  Routes.trust,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              '${AppConstants.appNameAr} · ${AppConstants.appNameEn} v${AppConstants.version}',
              style: context.text.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// Privacy settings and data deletion.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  Future<void> _run(
    BuildContext context,
    String message,
    Future<void> Function() action,
  ) async {
    if (!await confirm(context, message)) return;
    await action();
    if (context.mounted) context.toast(context.tr('تم', 'Done'));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('الخصوصية', 'Privacy'))),
      body: PageList(
        children: [
          NoticeBanner(
            context.tr(
              'بياناتك الشخصية (العبادات، الإشارات، التسجيلات، المواقع) تبقى على جهازك. لا حسابات ولا تحليلات ولا إعلانات. الشبكة تُستخدم فقط عند طلبك: البث، التنزيل، التحقق من المواقيت، البحث عن مدينة أو مساجد، والمساعد إن فعّلته.',
              'Your personal data (worship logs, bookmarks, recordings, locations) stays on your device. No accounts, analytics or ads. The network is used only when you ask: streaming, downloads, prayer validation, and place or mosque search.',
            ),
          ),
          SectionHeader(context.tr('الأذونات', 'Permissions')),
          AppCard(
            child: Text(
              context.tr(
                '• الموقع: عند الضغط على "استخدام موقعي" فقط، ويمكنك إدخال الموقع يدوياً.\n• الإشعارات والمنبهات الدقيقة: لتنبيهات الصلاة.\n• الإنترنت: للبث والتحديثات.\n• لا ميكروفون ولا جهات اتصال ولا كاميرا.',
                '• Location: only when you press "Use my location"; manual entry is always available.\n• Notifications and exact alarms: for prayer alerts.\n• Internet: for streaming and updates.\n• No microphone, contacts or camera.',
              ),
            ),
          ),
          SectionHeader(context.tr('الاتصال بالإنترنت', 'Network use')),
          SwitchListTile(
            title: Text(
              context.tr(
                'مقارنة المواقيت مع AlAdhan',
                'Compare prayer times with AlAdhan',
              ),
            ),
            subtitle: Text(
              context.tr(
                'يُرسل الإحداثيات والتاريخ عند الفحص فقط.',
                'Sends coordinates and date only when you run a check.',
              ),
            ),
            value: s.allowOnlinePrayer,
            onChanged: s.setAllowOnlinePrayer,
          ),
          SwitchListTile(
            title: Text(
              context.tr(
                'محتوى عبر الإنترنت (حديث، كلمات القرآن، مساجد)',
                'Online content (hadith, word meanings, mosques)',
              ),
            ),
            value: s.allowOnlineContent,
            onChanged: s.setAllowOnlineContent,
          ),
          SectionHeader(context.tr('حذف البيانات', 'Delete data')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: Text(
                    context.tr(
                      'مسح الذاكرة المؤقتة للشبكة',
                      'Clear network cache',
                    ),
                  ),
                  onTap: () => _run(
                    context,
                    context.tr(
                      'مسح الذاكرة المؤقتة؟',
                      'Clear cached responses?',
                    ),
                    () => context.read<HttpService>().clearCache(),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.download_done_outlined),
                  title: Text(
                    context.tr(
                      'حذف تلاوات القرآن المنزَّلة',
                      'Delete downloaded Quran audio',
                    ),
                  ),
                  onTap: () => _run(
                    context,
                    context.tr(
                      'حذف كل التلاوات المنزلة؟',
                      'Delete all downloaded recitations?',
                    ),
                    () => context.read<AudioDownloads>().deleteAll(),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.mic_off_outlined),
                  title: Text(
                    context.tr(
                      'حذف جميع تسجيلات الإذاعة',
                      'Delete all radio recordings',
                    ),
                  ),
                  onTap: () => _run(
                    context,
                    context.tr(
                      'حذف جميع التسجيلات نهائياً؟',
                      'Permanently delete all recordings?',
                    ),
                    () => context.read<RecordingController>().deleteAll(),
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.delete_forever_outlined,
                    color: context.cs.error,
                  ),
                  title: Text(
                    context.tr(
                      'حذف جميع بياناتي الشخصية',
                      'Delete all my personal data',
                    ),
                    style: TextStyle(color: context.cs.error),
                  ),
                  subtitle: Text(
                    context.tr(
                      'الإشارات، السجلات، العدادات، المواقع المحفوظة، الإعدادات، التنبيهات المجدولة',
                      'Bookmarks, logs, counters, saved locations, settings, scheduled alerts',
                    ),
                  ),
                  onTap: () => _run(
                    context,
                    context.tr(
                      'سيتم حذف كل بياناتك المحلية ولا يمكن التراجع.',
                      'All local data will be deleted. This cannot be undone.',
                    ),
                    () async {
                      final ctx = AppRouter.navigatorKey.currentContext;
                      if (ctx == null) return;
                      final prayer = ctx.read<PrayerController>();
                      final database = ctx.read<AppDatabase>();
                      final recordings = ctx.read<RecordingController>();
                      final downloads = ctx.read<AudioDownloads>();
                      final network = ctx.read<HttpService>();
                      final prefs = ctx.read<PrefsStore>();
                      await prayer.notifications.cancelEverything();
                      await database.wipeUserData();
                      await recordings.deleteAll();
                      await downloads.deleteAll();
                      await network.clearCache();
                      await prefs.clear();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// ALOUNI TRUST CENTER: where every piece of content comes from.
class TrustCenterScreen extends StatelessWidget {
  const TrustCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final st = c.notifications.status;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('مركز الثقة', 'Trust center'))),
      body: FutureBuilder<Map<String, dynamic>>(
        future: context.read<ContentService>().sources(),
        builder: (context, snap) {
          return PageList(
            children: [
              NoticeBanner(
                context.tr(
                  'كل محتوى ديني في التطبيق منسوب لمصدره. لا يُولَّد نص قرآني أو حديثي ولا تُخترع درجات أو فتاوى. إن غابت البيانات تظهر رسالة واضحة.',
                  'Every piece of religious content is attributed to its source. No Quran or hadith text is generated and no gradings or fatwas are invented. When data is unavailable a clear message is shown.',
                ),
              ),
              SectionHeader(context.tr('الحالة الحالية', 'Current status')),
              AppCard(
                child: Column(
                  children: [
                    InfoRow(
                      context.tr('طريقة الحساب', 'Prayer method'),
                      c.methodLabel,
                    ),
                    InfoRow(
                      context.tr('محرك الحساب', 'Calculation engine'),
                      PrayerController.sourceName,
                    ),
                    InfoRow(
                      context.tr('الإشعارات', 'Notifications'),
                      st.scheduledAt == null
                          ? context.tr('لم تُجدول بعد', 'not scheduled yet')
                          : '${st.count} ${context.tr('مجدولة', 'scheduled')} · ${st.exact ? context.tr('دقيقة', 'exact') : context.tr('تقريبية', 'inexact')}',
                    ),
                    InfoRow(
                      context.tr('آخر جدولة', 'Last scheduled'),
                      st.scheduledAt == null
                          ? '-'
                          : formatClock(st.scheduledAt!),
                    ),
                    InfoRow(
                      context.tr('بيانات القرآن', 'Quran data'),
                      context.tr(
                        'مضمَّنة (6236 آية) - تحدَّث عند إعادة بناء الأصول',
                        'bundled (6,236 ayahs) - updated when assets are rebuilt',
                      ),
                    ),
                  ],
                ),
              ),
              SectionHeader(
                context.tr('المصادر والتراخيص', 'Sources & licences'),
              ),
              if (!snap.hasData)
                const Center(child: CircularProgressIndicator()),
              for (final src
                  in ((snap.data?['sources'] as List?) ?? const [])
                      .cast<Map<String, dynamic>>())
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ExpansionTile(
                    shape: const Border(),
                    title: Text(
                      '${src['name']}',
                      style: context.text.titleSmall,
                    ),
                    subtitle: Text('${src['type']}'),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoRow('URL', '${src['url']}'),
                      InfoRow(
                        context.tr('الترخيص', 'Licence'),
                        '${src['license']}',
                      ),
                      InfoRow(
                        context.tr('آخر تحديث', 'Last update'),
                        '${src['last_update']}',
                      ),
                      InfoRow(
                        context.tr('التحقق', 'Verification'),
                        '${src['verification']}',
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Convenience used by the router to avoid importing permission code in many places.
PermissionService permissionsOf(BuildContext context) =>
    context.read<PermissionService>();
