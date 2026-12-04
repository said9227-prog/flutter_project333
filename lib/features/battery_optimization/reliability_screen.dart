import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/widgets/ui.dart';
import '../prayer_notifications/notification_engine.dart';
import '../prayer_times/presentation/prayer_controller.dart';
import '../settings/settings_controller.dart';

/// Notification & battery reliability checklist. Everything here is optional
/// guidance - the app never forces users to disable all battery restrictions.
class ReliabilityScreen extends StatefulWidget {
  const ReliabilityScreen({super.key});

  @override
  State<ReliabilityScreen> createState() => _ReliabilityScreenState();
}

class _ReliabilityScreenState extends State<ReliabilityScreen>
    with WidgetsBindingObserver {
  ReliabilityPermissions? _perm;
  bool _enabled = false;
  bool _exact = false;
  int _pending = 0;
  List<ChannelInfo> _channels = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from system settings: re-check, and re-plan alarms because a
    // permission may have changed.
    if (state == AppLifecycleState.resumed) {
      _refresh();
      context.read<PrayerController>().reschedule(isAr: context.isAr);
    }
  }

  Future<void> _refresh() async {
    final engine = context.read<PrayerController>().notifications;
    final perm = await context.read<PermissionService>().snapshot();
    final enabled = await engine.notificationsEnabled();
    final exact = await engine.canScheduleExact();
    final pending = await engine.pendingCount();
    final channels = await engine.channelStatus();
    if (!mounted) return;
    setState(() {
      _perm = perm;
      _enabled = enabled;
      _exact = exact;
      _pending = pending;
      _channels = channels;
    });
  }

  Widget _row(
    BuildContext context,
    String title,
    String detail,
    bool? ok, {
    Widget? action,
  }) {
    final cs = context.cs;
    final icon = ok == null
        ? Icons.help_outline
        : (ok ? Icons.check_circle : Icons.error_outline);
    final color = ok == null ? cs.outline : (ok ? cs.primary : cs.error);
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title),
      subtitle: Text(detail),
      trailing: action,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final settings = context.watch<SettingsController>();
    final perms = context.read<PermissionService>();
    final engine = c.notifications;
    final st = engine.status;
    final isAr = context.isAr;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('الموثوقية والبطارية', 'Reliability & battery')),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: PageList(
          children: [
            NoticeBanner(
              context.tr(
                'يستخدم العوني منبّهات النظام الدقيقة ولا يعمل بخدمة خلفية دائمة. بعض الشركات المصنّعة تقيّد التطبيقات؛ لا نضمن 100% لكننا نطبّق كل الوسائل المدعومة.',
                'ALOUNI uses precise system alarms and no permanent background service. Some manufacturers restrict apps: 100% delivery cannot be guaranteed, but every supported mechanism is used.',
              ),
            ),
            SectionHeader(context.tr('الأذونات', 'Permissions')),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _row(
                    context,
                    context.tr('إذن الإشعارات', 'Notification permission'),
                    _enabled
                        ? context.tr('مفعّل', 'Enabled')
                        : context.tr(
                            'معطّل - لن تظهر التنبيهات',
                            'Disabled - alerts will not appear',
                          ),
                    _enabled,
                    action: _enabled
                        ? null
                        : TextButton(
                            onPressed: () async {
                              await engine.requestNotificationPermission();
                              await perms.requestNotifications();
                              await _refresh();
                              if (context.mounted) {
                                await c.reschedule(isAr: isAr);
                              }
                            },
                            child: Text(context.tr('تفعيل', 'Allow')),
                          ),
                  ),
                  _row(
                    context,
                    context.tr('المنبّهات الدقيقة', 'Exact alarms'),
                    _exact
                        ? context.tr(
                            'مسموح: تنبيهات في الدقيقة المحددة',
                            'Allowed: alerts fire at the exact minute',
                          )
                        : context.tr(
                            'غير مسموح: قد تتأخر التنبيهات',
                            'Not allowed: alerts may be delayed',
                          ),
                    _exact,
                    action: _exact
                        ? null
                        : TextButton(
                            onPressed: () async {
                              await engine.requestExactAlarmPermission();
                              await perms.requestExactAlarms();
                              await _refresh();
                              if (context.mounted) {
                                await c.reschedule(isAr: isAr);
                              }
                            },
                            child: Text(context.tr('سماح', 'Allow')),
                          ),
                  ),
                  _row(
                    context,
                    context.tr('تحسين البطارية', 'Battery optimisation'),
                    _perm?.batteryOptimizationIgnored == true
                        ? context.tr(
                            'التطبيق مستثنى من التحسين',
                            'App is exempt from optimisation',
                          )
                        : context.tr(
                            'اختياري: استثناء التطبيق يحسّن الموثوقية على بعض الأجهزة',
                            'Optional: exempting the app improves reliability on some devices',
                          ),
                    _perm?.batteryOptimizationIgnored,
                    action: TextButton(
                      onPressed: () async {
                        await perms.requestIgnoreBatteryOptimizations();
                        await _refresh();
                      },
                      child: Text(context.tr('طلب', 'Request')),
                    ),
                  ),
                  _row(
                    context,
                    context.tr(
                      'الموقع (عند الحاجة فقط)',
                      'Location (only when needed)',
                    ),
                    _perm?.location == true
                        ? context.tr('ممنوح', 'Granted')
                        : context.tr(
                            'غير ممنوح - يمكنك إدخال الموقع يدوياً',
                            'Not granted - you can enter the location manually',
                          ),
                    _perm?.location,
                  ),
                ],
              ),
            ),
            SectionHeader(
              context.tr('قنوات الإشعارات', 'Notification channels'),
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  if (_channels.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        context.tr(
                          'لا توجد معلومات عن القنوات.',
                          'No channel information available.',
                        ),
                      ),
                    ),
                  for (final ch in _channels)
                    _row(
                      context,
                      ch.name,
                      ch.blocked
                          ? context.tr(
                              'محجوبة من النظام',
                              'Blocked by the system',
                            )
                          : '${context.tr('الأهمية', 'Importance')}: ${ch.importance.name}',
                      !ch.blocked,
                    ),
                ],
              ),
            ),
            SectionHeader(context.tr('صوت الأذان', 'Adhan audio')),
            AppCard(
              padding: EdgeInsets.zero,
              child: _row(
                context,
                context.tr('ملف الأذان', 'Adhan file'),
                settings.adhanFileInstalled
                    ? context.tr(
                        'مفعّل: قناة الأذان تستخدم adhan.mp3',
                        'Enabled: the Adhan channel uses adhan.mp3',
                      )
                    : context.tr(
                        'غير مهيأ: يُستخدم التنبيه القصير',
                        'Not configured: the short notification is used',
                      ),
                settings.adhanFileInstalled,
              ),
            ),
            SectionHeader(context.tr('حالة الجدولة', 'Scheduling status')),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow(
                    context.tr('منبّهات مجدولة', 'Scheduled alerts'),
                    '${st.count} (${context.tr('معلّقة في النظام', 'pending in system')}: $_pending)',
                  ),
                  InfoRow(
                    context.tr('آخر جدولة', 'Last planned'),
                    st.scheduledAt?.toString().substring(0, 16) ?? '-',
                  ),
                  InfoRow(
                    context.tr('أول/آخر تنبيه', 'First / last alert'),
                    '${st.firstAt?.toString().substring(0, 16) ?? '-'} → ${st.lastAt?.toString().substring(0, 16) ?? '-'}',
                  ),
                  InfoRow(
                    context.tr('الموقع', 'Location'),
                    st.place.isEmpty ? '-' : st.place,
                  ),
                  InfoRow(
                    context.tr('ملاحظة', 'Note'),
                    st.message.isEmpty ? '-' : st.message,
                  ),
                  if (st.errors > 0)
                    InfoRow(context.tr('أخطاء', 'Errors'), '${st.errors}'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: c.hasLocation
                            ? () async {
                                await c.reschedule(isAr: isAr);
                                await _refresh();
                              }
                            : null,
                        icon: const Icon(Icons.refresh),
                        label: Text(context.tr('إعادة الجدولة', 'Reschedule')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await engine.showTest(isAr: isAr);
                        },
                        icon: const Icon(Icons.notifications_none),
                        label: Text(context.tr('اختبار فوري', 'Test now')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final at = await engine.scheduleTestIn(
                            const Duration(minutes: 1),
                            isAr: isAr,
                          );
                          if (context.mounted) {
                            context.toast(
                              at == null
                                  ? context.tr(
                                      'غير مدعوم هنا',
                                      'Not supported here',
                                    )
                                  : context.tr(
                                      'أغلق التطبيق وانتظر دقيقة',
                                      'Close the app and wait one minute',
                                    ),
                            );
                          }
                        },
                        icon: const Icon(Icons.timer_outlined),
                        label: Text(
                          context.tr('اختبار بعد دقيقة', 'Test in 1 minute'),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: perms.openSettings,
                        icon: const Icon(Icons.settings_outlined),
                        label: Text(
                          context.tr('إعدادات التطبيق', 'App settings'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SectionHeader(
              context.tr('تعليمات حسب الجهاز', 'Device-specific guidance'),
            ),
            _oem(
              context,
              'Google Pixel / Android One',
              context.tr(
                'عادةً لا يلزم شيء إضافي. تأكد من السماح بالإشعارات والمنبّهات الدقيقة.',
                'Usually nothing extra is needed. Make sure notifications and exact alarms are allowed.',
              ),
            ),
            _oem(
              context,
              'Samsung (One UI)',
              context.tr(
                'الإعدادات > البطارية > حدود استخدام الخلفية: أزل العوني من "التطبيقات النائمة" وأضفه إلى "التطبيقات التي لا تنام".',
                'Settings > Battery > Background usage limits: remove ALOUNI from "Sleeping apps" and add it to "Never sleeping apps".',
              ),
            ),
            _oem(
              context,
              'Xiaomi / Redmi / POCO (MIUI, HyperOS)',
              context.tr(
                'الإعدادات > التطبيقات > العوني: فعّل "التشغيل التلقائي" واختر توفير البطارية "بلا قيود".',
                'Settings > Apps > ALOUNI: enable "Autostart" and set Battery saver to "No restrictions".',
              ),
            ),
            _oem(
              context,
              'Huawei / Honor',
              context.tr(
                'الإعدادات > البطارية > تشغيل التطبيق: اختر العوني ثم "إدارة يدوية" وفعّل التشغيل التلقائي والتشغيل في الخلفية.',
                'Settings > Battery > App launch: pick ALOUNI, choose "Manage manually" and enable auto-launch and run in background.',
              ),
            ),
            _oem(
              context,
              'OPPO / Realme / OnePlus / Vivo',
              context.tr(
                'الإعدادات > البطارية: اسمح بالنشاط في الخلفية، وفعّل التشغيل التلقائي للتطبيق، وقفل التطبيق في قائمة التطبيقات الأخيرة إن وُجد الخيار.',
                'Settings > Battery: allow background activity, enable auto-start for the app, and lock the app in the recents list if available.',
              ),
            ),
            const SizedBox(height: 8),
            NoticeBanner(
              context.tr(
                'لا تحتاج إلى تعطيل كل قيود البطارية. جرّب "اختبار بعد دقيقة"؛ إذا وصل التنبيه والتطبيق مغلق فالإعدادات كافية.',
                'You do not need to disable all battery restrictions. Try "Test in 1 minute": if the alert arrives while the app is closed, your settings are sufficient.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _oem(BuildContext context, String name, String text) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ExpansionTile(
      title: Text(name),
      shape: const Border(),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(text)],
    ),
  );
}
