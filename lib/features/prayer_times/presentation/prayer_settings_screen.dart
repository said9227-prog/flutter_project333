import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../core/widgets/ui.dart';
import '../data/local_prayer_engine.dart';
import '../domain/prayer_models.dart';
import 'prayer_controller.dart';

/// Calculation method, Asr rule, custom angles, high-latitude rule and manual
/// minute adjustments. The chosen method is never changed automatically.
class PrayerSettingsScreen extends StatelessWidget {
  const PrayerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final s = c.settings;
    final params = c.engine.buildParameters(s, c.location?.latitude ?? 0);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('إعدادات الحساب', 'Calculation settings')),
      ),
      body: PageList(
        children: [
          NoticeBanner(
            context.tr(
              'الطريقة المحددة: ${c.methodLabel}. لن يغيّر التطبيق طريقتك تلقائياً أبداً.',
              'Selected method: ${c.methodLabel}. ALOUNI never changes your method automatically.',
            ),
          ),
          SectionHeader(context.tr('طريقة الحساب', 'Calculation method')),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: s.method,
                items: [
                  for (final m in LocalPrayerEngine.methods)
                    DropdownMenuItem(
                      value: m.name,
                      child: Text(
                        m.displayName,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    c.updateSettings(
                      s.copyWith(method: v, clearCustomAngles: true),
                    );
                  }
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              context.tr(
                'زاوية الفجر ${params.fajrAngle}° · العشاء ${params.ishaInterval != null && params.ishaInterval! > 0 ? '${params.ishaInterval} دقيقة بعد المغرب' : '${params.ishaAngle}°'}',
                'Fajr angle ${params.fajrAngle}° · Isha ${params.ishaInterval != null && params.ishaInterval! > 0 ? '${params.ishaInterval} min after Maghrib' : '${params.ishaAngle}°'}',
              ),
              style: context.text.bodySmall,
            ),
          ),
          SectionHeader(context.tr('العصر', 'Asr calculation')),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'shafi',
                label: Text(
                  context.tr('قياسي (ظل مثله)', 'Standard (1x shadow)'),
                ),
              ),
              ButtonSegment(
                value: 'hanafi',
                label: Text(
                  context.tr('حنفي (ظل مثليه)', 'Hanafi (2x shadow)'),
                ),
              ),
            ],
            selected: {s.madhab},
            onSelectionChanged: (v) =>
                c.updateSettings(s.copyWith(madhab: v.first)),
          ),
          SectionHeader(context.tr('زوايا مخصصة', 'Custom angles')),
          AppCard(
            child: Column(
              children: [
                Text(
                  context.tr(
                    'اتركها فارغة لاستخدام زوايا الطريقة المختارة.',
                    'Leave empty to use the selected method angles.',
                  ),
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _AngleField(
                        label: context.tr('الفجر °', 'Fajr °'),
                        value: s.customFajrAngle,
                        onSaved: (v) =>
                            c.updateSettings(s.copyWith(customFajrAngle: v)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AngleField(
                        label: context.tr('العشاء °', 'Isha °'),
                        value: s.customIshaAngle,
                        onSaved: (v) =>
                            c.updateSettings(s.copyWith(customIshaAngle: v)),
                      ),
                    ),
                  ],
                ),
                if (s.hasCustomAngles)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () =>
                          c.updateSettings(s.copyWith(clearCustomAngles: true)),
                      child: Text(
                        context.tr(
                          'إعادة زوايا الطريقة',
                          'Reset to method angles',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SectionHeader(context.tr('خطوط العرض العالية', 'High latitudes')),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: s.highLatitude,
                items: [
                  DropdownMenuItem(
                    value: 'auto',
                    child: Text(
                      context.tr(
                        'تلقائي (سُبع الليل فوق 48°)',
                        'Automatic (one-seventh above 48°)',
                      ),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'middle',
                    child: Text(
                      context.tr('منتصف الليل', 'Middle of the night'),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'seventh',
                    child: Text(
                      context.tr('سُبع الليل', 'One-seventh of the night'),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'angle',
                    child: Text(context.tr('حسب الزاوية', 'Angle-based')),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) c.updateSettings(s.copyWith(highLatitude: v));
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              context.tr(
                'عندما لا يصل الشفق إلى الزاوية المحددة يُقدَّر الفجر والعشاء بجزء من الليل حسب القاعدة. لا تُخترع أوقات: إذا كانت النتيجة غير منطقية تُعرض رسالة تحذير.',
                'When twilight never reaches the chosen angle, Fajr/Isha are limited to a portion of the night according to this rule. No times are invented: if the result is not valid, a warning is shown.',
              ),
              style: context.text.bodySmall,
            ),
          ),
          SectionHeader(
            context.tr(
              'أقرب بلد/يوم (للمناطق القطبية)',
              'Polar circle resolution',
            ),
          ),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: s.polar,
                items: [
                  DropdownMenuItem(
                    value: 'unresolved',
                    child: Text(
                      context.tr('بدون حل (الافتراضي)', 'Unresolved (default)'),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'aqrabBalad',
                    child: Text(
                      context.tr('أقرب بلد', 'Aqrab al-Balad (nearest place)'),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'aqrabYaum',
                    child: Text(
                      context.tr('أقرب يوم', 'Aqrab al-Yaum (nearest day)'),
                    ),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) c.updateSettings(s.copyWith(polar: v));
                },
              ),
            ),
          ),
          SectionHeader(
            context.tr('تعديل يدوي بالدقائق', 'Manual minute adjustments'),
          ),
          AppCard(
            child: Column(
              children: [
                for (final p in PrayerName.values)
                  Row(
                    children: [
                      Expanded(child: Text(context.tr(p.ar, p.en))),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () => _adjust(c, p, -1),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${s.adjustmentFor(p) > 0 ? '+' : ''}${s.adjustmentFor(p)}',
                          textAlign: TextAlign.center,
                          style: context.text.titleMedium,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => _adjust(c, p, 1),
                      ),
                    ],
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () =>
                        c.updateSettings(s.copyWith(adjustments: {})),
                    child: Text(
                      context.tr('تصفير التعديلات', 'Reset adjustments'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NoticeBanner(
            context.tr(
              'أم القرى: العشاء بعد المغرب بـ 90 دقيقة (والتقويم الرسمي يزيد 30 دقيقة في رمضان؛ يمكنك إضافتها يدوياً).',
              'Umm al-Qura: Isha is 90 minutes after Maghrib (the official timetable adds 30 minutes in Ramadan; add it manually if you follow it).',
            ),
            kind: NoticeKind.info,
          ),
        ],
      ),
    );
  }

  void _adjust(PrayerController c, PrayerName p, int delta) {
    final map = Map<String, int>.from(c.settings.adjustments);
    map[p.name] = ((map[p.name] ?? 0) + delta).clamp(-60, 60);
    c.updateSettings(c.settings.copyWith(adjustments: map));
  }
}

class _AngleField extends StatefulWidget {
  const _AngleField({
    required this.label,
    required this.value,
    required this.onSaved,
  });
  final String label;
  final double? value;
  final ValueChanged<double?> onSaved;

  @override
  State<_AngleField> createState() => _AngleFieldState();
}

class _AngleFieldState extends State<_AngleField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.value?.toString() ?? '',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: widget.label),
      onSubmitted: (v) {
        final d = double.tryParse(v);
        if (d != null && d > 0 && d < 30) {
          widget.onSaved(d);
        } else if (v.isEmpty) {
          widget.onSaved(null);
        } else {
          context.toast(
            context.tr(
              'أدخل زاوية بين 1 و 29',
              'Enter an angle between 1 and 29',
            ),
          );
        }
      },
    );
  }
}
