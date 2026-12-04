import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/widgets/ui.dart';
import '../prayer_times/domain/prayer_models.dart';
import '../prayer_times/presentation/prayer_controller.dart';
import '../settings/settings_controller.dart';
import 'notification_engine.dart';

/// Per-prayer alert style, pre-prayer reminders, persistent notification and
/// Suhoor reminder.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final settings = context.watch<SettingsController>();
    final engine = c.notifications;
    final prefs = engine.prefs;
    final isAr = context.isAr;

    Future<void> save(NotificationPrefs p) =>
        c.updateNotificationPrefs(p, isAr: isAr);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('تنبيهات الصلاة', 'Prayer alerts')),
      ),
      body: PageList(
        children: [
          if (!c.hasLocation)
            NoticeBanner(
              context.tr(
                'حدّد موقعك أولاً حتى تُجدول التنبيهات.',
                'Set your location first so alerts can be scheduled.',
              ),
              kind: NoticeKind.warning,
            ),
          NoticeBanner(
            context.tr(
              'تُحسب المواقيت وتُجدول محلياً لسبعة أيام قادمة ولا تحتاج إلى إنترنت وقت الأذان. لا يمكن ضمان وصول التنبيه 100% على كل أجهزة أندرويد؛ راجع شاشة الموثوقية.',
              'Times are calculated and scheduled locally for the next 7 days and need no internet at prayer time. Delivery cannot be guaranteed 100% on every Android device; see the Reliability screen.',
            ),
          ),
          SectionHeader(
            context.tr('نمط التنبيه لكل صلاة', 'Alert style per prayer'),
          ),
          AppCard(
            child: Column(
              children: [
                for (final p in PrayerName.obligatory)
                  Row(
                    children: [
                      Icon(p.icon, size: 20, color: context.cs.primary),
                      const SizedBox(width: 10),
                      Expanded(child: Text(context.tr(p.ar, p.en))),
                      DropdownButton<AlertMode>(
                        value: prefs.modeFor(p),
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final m in AlertMode.values)
                            DropdownMenuItem(
                              value: m,
                              child: Text(context.tr(m.ar, m.en)),
                            ),
                        ],
                        onChanged: (m) {
                          if (m == null) return;
                          save(
                            prefs.copyWith(
                              modes: {...prefs.modes, p.name: m.name},
                            ),
                          );
                        },
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (!settings.adhanFileInstalled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: NoticeBanner(
                context.tr(
                  'صوت الأذان الكامل غير مُضمَّن (حقوق الملكية). أضف ملف adhan.mp3 مرخّصاً كما في README ثم فعّل الخيار أدناه؛ وإلا يُستخدم التنبيه القصير.',
                  'The full Adhan sound is not bundled (copyright). Add a licensed adhan.mp3 as described in the README, then enable the option below; otherwise the short notification is used.',
                ),
                kind: NoticeKind.warning,
              ),
            ),
          SwitchListTile(
            title: Text(
              context.tr(
                'ملف الأذان مثبّت في التطبيق',
                'Adhan audio file is installed in the app',
              ),
            ),
            subtitle: Text(
              context.tr(
                'res/raw/adhan.mp3 أُضيف قبل البناء',
                'res/raw/adhan.mp3 added before building',
              ),
            ),
            value: settings.adhanFileInstalled,
            onChanged: (v) async {
              settings.setAdhanFileInstalled(v);
              await c.notifications.ensureChannels(adhanInstalled: v);
              await c.reschedule(isAr: isAr);
            },
          ),
          SectionHeader(context.tr('تذكير قبل الصلاة', 'Pre-prayer reminders')),
          Wrap(
            spacing: 8,
            children: [
              for (final m in const [5, 10, 15, 20, 30, 45])
                FilterChip(
                  label: Text(context.tr('$m د', '$m min')),
                  selected: prefs.reminderMinutes.contains(m),
                  onSelected: (on) {
                    final list = [...prefs.reminderMinutes];
                    if (on) {
                      if (list.length >= 2) list.removeAt(0);
                      list.add(m);
                    } else {
                      list.remove(m);
                    }
                    save(prefs.copyWith(reminderMinutes: list));
                  },
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              context.tr(
                'يمكن اختيار تذكيرين كحد أقصى.',
                'Up to two reminders can be selected.',
              ),
              style: context.text.bodySmall,
            ),
          ),
          SectionHeader(
            context.tr('الإشعار الدائم', 'Persistent notification'),
          ),
          SwitchListTile(
            title: Text(
              context.tr(
                'عرض الصلاة القادمة والوقت المتبقي',
                'Show next prayer and remaining time',
              ),
            ),
            subtitle: Text(
              context.tr(
                'إشعار معلوماتي مع عدّاد تنازلي وأزرار فتح التطبيق وإعدادات الصلاة. لا يضمن وصول الأذان.',
                'Informational notification with countdown plus Open app / Prayer settings actions. It does not guarantee Adhan delivery.',
              ),
            ),
            value: prefs.persistent,
            onChanged: (v) => save(prefs.copyWith(persistent: v)),
          ),
          SectionHeader(
            context.tr('تذكير السحور (رمضان)', 'Suhoor reminder (Ramadan)'),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final m in const [0, 15, 30, 45, 60])
                ChoiceChip(
                  label: Text(
                    m == 0
                        ? context.tr('إيقاف', 'Off')
                        : context.tr('$m د قبل الفجر', '$m min before Fajr'),
                  ),
                  selected: prefs.suhoorMinutes == m,
                  onSelected: (_) => save(prefs.copyWith(suhoorMinutes: m)),
                ),
            ],
          ),
          SectionHeader(context.tr('الجدولة الحالية', 'Current scheduling')),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoRow(
                  context.tr('عدد التنبيهات', 'Alerts scheduled'),
                  '${engine.status.count}',
                ),
                InfoRow(
                  context.tr('النمط', 'Alarm type'),
                  engine.status.exact
                      ? context.tr('دقيق', 'Exact')
                      : context.tr('غير دقيق', 'Inexact'),
                ),
                InfoRow(
                  context.tr('آخر جدولة', 'Last scheduled'),
                  engine.status.scheduledAt?.toString().substring(0, 16) ?? '-',
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: c.hasLocation
                            ? () => c.reschedule(isAr: isAr)
                            : null,
                        icon: const Icon(Icons.refresh),
                        label: Text(
                          context.tr('إعادة الجدولة', 'Reschedule now'),
                        ),
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () =>
                      Navigator.pushNamed(context, Routes.reliability),
                  icon: const Icon(Icons.battery_saver),
                  label: Text(
                    context.tr('الموثوقية والبطارية', 'Reliability & battery'),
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
