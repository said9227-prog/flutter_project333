import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../core/utilities/formatters.dart';
import '../../../core/utilities/timezones.dart';
import '../../../core/widgets/ui.dart';
import '../../settings/settings_controller.dart';
import '../data/prayer_accuracy_system.dart';
import 'prayer_controller.dart';

/// ALOUNI PRAYER ACCURACY SYSTEM: transparent local-vs-online comparison and
/// diagnostics log.
class PrayerAccuracyScreen extends StatefulWidget {
  const PrayerAccuracyScreen({super.key});

  @override
  State<PrayerAccuracyScreen> createState() => _PrayerAccuracyScreenState();
}

class _PrayerAccuracyScreenState extends State<PrayerAccuracyScreen> {
  bool _running = false;
  List<DiagnosticEntry> _logs = [];

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    final l = await context.read<PrayerController>().accuracy.recentLogs();
    if (mounted) setState(() => _logs = l);
  }

  Future<void> _run() async {
    setState(() => _running = true);
    await context.read<PrayerController>().runAccuracyCheck();
    await _loadLogs();
    if (mounted) setState(() => _running = false);
  }

  Color _levelColor(BuildContext context, DiscrepancyLevel l) => switch (l) {
    DiscrepancyLevel.match => context.cs.primary,
    DiscrepancyLevel.minor => context.cs.tertiary,
    DiscrepancyLevel.significant => context.cs.error,
    DiscrepancyLevel.unavailable => context.cs.outline,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final s = context.watch<SettingsController>();
    final r = c.report;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('دقة المواقيت', 'Prayer accuracy')),
      ),
      body: PageList(
        children: [
          NoticeBanner(
            context.tr(
              'الحساب المحلي هو المرجع دائماً ويعمل بدون إنترنت. المقارنة عبر الإنترنت للتحقق فقط ولا تستبدل نتيجتك تلقائياً.',
              'The local calculation is always the reference and works offline. The online comparison is for validation only and never replaces your result automatically.',
            ),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            title: Text(
              context.tr(
                'السماح بالمقارنة عبر الإنترنت (AlAdhan)',
                'Allow online comparison (AlAdhan)',
              ),
            ),
            subtitle: Text(
              context.tr(
                'يُرسل الإحداثيات والتاريخ فقط عند الضغط على "فحص".',
                'Coordinates and date are sent only when you press "Check".',
              ),
            ),
            value: s.allowOnlinePrayer,
            onChanged: s.setAllowOnlinePrayer,
          ),
          FilledButton.icon(
            onPressed: (_running || !c.hasLocation) ? null : _run,
            icon: _running
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.fact_check_outlined),
            label: Text(context.tr('فحص الآن', 'Check now')),
          ),
          if (r == null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                context.tr('لم يتم الفحص بعد.', 'No check has been run yet.'),
                textAlign: TextAlign.center,
              ),
            )
          else ...[
            SectionHeader(context.tr('النتيجة', 'Result')),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow(
                    context.tr('المصدر المعتمد', 'Authoritative source'),
                    context.tr('حساب محلي', 'Local calculation'),
                  ),
                  InfoRow(context.tr('الطريقة', 'Method'), c.methodLabel),
                  InfoRow(
                    context.tr('المصدر الآخر', 'Online source'),
                    r.onlineAvailable
                        ? 'AlAdhan${r.onlineFromCache ? ' (${context.tr('نسخة مخزنة', 'cached copy')})' : ''}'
                        : (r.onlineAttempted
                              ? context.tr('غير متاح', 'unavailable')
                              : context.tr(
                                  'معطّل / لم يُطلب',
                                  'off / not requested',
                                )),
                  ),
                  InfoRow(
                    context.tr('وقت الفحص', 'Checked at'),
                    formatClock(r.checkedAt),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (r.invalidCoordinates)
              NoticeBanner(
                context.tr(
                  'الإحداثيات غير صالحة.',
                  'The coordinates are invalid.',
                ),
                kind: NoticeKind.warning,
              ),
            if (r.onlineAvailable && !r.hasAnyDifference)
              NoticeBanner(
                context.tr(
                  'الحساب المحلي يطابق المصدر الإلكتروني ضمن دقيقتين.',
                  'The local calculation matches the online source within 2 minutes.',
                ),
                kind: NoticeKind.success,
              ),
            if (r.hasSignificantDifference)
              NoticeBanner(
                context.tr(
                  'فروق كبيرة (أكثر من 5 دقائق). السبب المحتمل: اختلاف طريقة الحساب أو المنطقة الزمنية أو قواعد خطوط العرض العالية. لم يتم تغيير أي شيء.',
                  'Significant differences (over 5 minutes). Likely causes: different method, time zone or high-latitude rule. Nothing was changed.',
                ),
                kind: NoticeKind.warning,
              ),
            for (final m in r.messages) ...[
              const SizedBox(height: 8),
              NoticeBanner(m, kind: NoticeKind.warning),
            ],
            if (r.comparisons.isNotEmpty && r.onlineAvailable) ...[
              SectionHeader(
                context.tr('مقارنة تفصيلية', 'Detailed comparison'),
              ),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final cmp in r.comparisons)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          cmp.prayer.icon,
                          color: _levelColor(context, cmp.level),
                        ),
                        title: Text(context.tr(cmp.prayer.ar, cmp.prayer.en)),
                        subtitle: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            'ALOUNI ${formatClock(TimeZones.toZone(cmp.local, c.location?.timezone))}'
                            '   ·   AlAdhan ${cmp.online == null ? '--:--' : formatClock(TimeZones.toZone(cmp.online!, c.location?.timezone))}',
                          ),
                        ),
                        trailing: Text(
                          cmp.diffMinutes == null
                              ? '-'
                              : '${cmp.diffMinutes! > 0 ? '+' : ''}${cmp.diffMinutes} ${context.tr('د', 'min')}',
                          style: TextStyle(
                            color: _levelColor(context, cmp.level),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (r.suggestedAdjustments.isNotEmpty) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.tune),
                  label: Text(
                    context.tr(
                      'تطبيق الفروق كتعديلات يدوية (اختياري)',
                      'Apply differences as manual adjustments (optional)',
                    ),
                  ),
                  onPressed: () async {
                    final ok = await confirm(
                      context,
                      context.tr(
                        'سيتم إضافة الفروق إلى التعديلات اليدوية. طريقة الحساب لن تتغير.',
                        'The differences will be added to your manual adjustments. Your method stays unchanged.',
                      ),
                    );
                    if (ok) await c.applySuggestedAdjustments();
                  },
                ),
              ],
            ],
          ],
          SectionHeader(
            context.tr('سجل التشخيص', 'Diagnostics log'),
            actionLabel: context.tr('مسح', 'Clear'),
            onAction: () async {
              await c.accuracy.clearLogs();
              await _loadLogs();
            },
          ),
          if (_logs.isEmpty)
            Text(context.tr('لا توجد سجلات.', 'No log entries.')),
          for (final e in _logs)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                e.level == 'error'
                    ? Icons.error_outline
                    : e.level == 'warn'
                    ? Icons.warning_amber
                    : Icons.info_outline,
                size: 18,
              ),
              title: Text(e.message, style: context.text.bodySmall),
              subtitle: Text(
                '${e.tag} · ${e.time.toLocal().toString().substring(0, 16)}',
                style: context.text.labelSmall,
              ),
            ),
        ],
      ),
    );
  }
}
