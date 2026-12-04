import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/storage/app_database.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import '../hijri_calendar/hijri_calendar_screen.dart';

/// Fasting calendar: recommended and prohibited days (calculated Hijri dates)
/// with a private "I fasted" log.
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  Set<String> _fasted = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await context.read<AppDatabase>().rows(
      'worship_log',
      where: "key = 'fast' AND value = 1",
    );
    if (mounted) {
      setState(() => _fasted = {for (final r in rows) r['day'] as String});
    }
  }

  /// (label, kind) where kind: 'obligatory' | 'recommended' | 'prohibited'
  List<(String, String)> _rulings(BuildContext context, DateTime d) {
    final h = HijriTools.fromGregorian(d);
    final out = <(String, String)>[];
    if (h.hMonth == 9) {
      out.add((
        context.tr('رمضان (فرض)', 'Ramadan (obligatory)'),
        'obligatory',
      ));
    }
    if (h.hMonth == 10 && h.hDay == 1) {
      out.add((
        context.tr('عيد الفطر: يحرم الصيام', 'Eid al-Fitr: fasting prohibited'),
        'prohibited',
      ));
    }
    if (h.hMonth == 12 && h.hDay == 10) {
      out.add((
        context.tr(
          'عيد الأضحى: يحرم الصيام',
          'Eid al-Adha: fasting prohibited',
        ),
        'prohibited',
      ));
    }
    if (h.hMonth == 12 && h.hDay >= 11 && h.hDay <= 13) {
      out.add((
        context.tr(
          'التشريق: يُنهى عن الصيام (للحاج المتمتع الذي لا هدي له رخصة عند بعضهم)',
          'Tashreeq: fasting discouraged (some scholars allow it for a pilgrim without a sacrifice)',
        ),
        'prohibited',
      ));
    }
    if (h.hMonth == 12 && h.hDay == 9) {
      out.add((
        context.tr('يوم عرفة (لغير الحاج)', 'Day of Arafah (for non-pilgrims)'),
        'recommended',
      ));
    }
    if (h.hMonth == 1 && (h.hDay == 9 || h.hDay == 10)) {
      out.add((
        h.hDay == 10
            ? context.tr('عاشوراء', 'Ashura')
            : context.tr('تاسوعاء', 'Tasu\'a (9th)'),
        'recommended',
      ));
    }
    if (h.hMonth != 9 &&
        h.hDay >= 13 &&
        h.hDay <= 15 &&
        !(h.hMonth == 12 && h.hDay >= 11) &&
        !(h.hMonth == 10 && h.hDay == 1)) {
      out.add((context.tr('الأيام البيض', 'White Day'), 'recommended'));
    }
    if (h.hMonth == 10 && h.hDay >= 2) {
      out.add((context.tr('ست من شوال', 'Six days of Shawwal'), 'recommended'));
    }
    if (h.hMonth != 9 &&
        (d.weekday == DateTime.monday || d.weekday == DateTime.thursday)) {
      out.add((
        d.weekday == DateTime.monday
            ? context.tr('الاثنين', 'Monday')
            : context.tr('الخميس', 'Thursday'),
        'recommended',
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final monthPrefix = '${_month.year}-${two(_month.month)}';
    final count = _fasted.where((d) => d.startsWith(monthPrefix)).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('تقويم الصيام', 'Fasting calendar')),
      ),
      body: PageList(
        children: [
          NoticeBanner(
            context.tr(
              'يعتمد على التواريخ الهجرية المحسوبة؛ قد تختلف بيوم عن إعلان بلدك. الصيام المسنون: الاثنين والخميس (مسلم 1162)، الأيام البيض، عرفة، عاشوراء مع التاسع، وست من شوال (مسلم 1164).',
              'Based on calculated Hijri dates, which may differ by a day from your country\'s announcement. Recommended: Mondays and Thursdays (Muslim 1162), the White Days, Arafah, Ashura with the 9th, and six days of Shawwal (Muslim 1164).',
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1),
                ),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${_month.year}-${two(_month.month)}  ·  ${context.tr('صمتُ', 'Fasted')}: $count',
                    style: context.text.titleMedium,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1),
                ),
              ),
            ],
          ),
          for (var i = 1; i <= days; i++)
            Builder(
              builder: (context) {
                final d = DateTime(_month.year, _month.month, i);
                final key = dayKey(d);
                final h = HijriTools.fromGregorian(d);
                final rulings = _rulings(context, d);
                final prohibited = rulings.any((r) => r.$2 == 'prohibited');
                final fasted = _fasted.contains(key);
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  color: prohibited
                      ? context.cs.errorContainer.withValues(alpha: 0.4)
                      : (rulings.isNotEmpty
                            ? context.cs.primaryContainer.withValues(alpha: 0.5)
                            : null),
                  child: ListTile(
                    dense: true,
                    leading: SizedBox(
                      width: 44,
                      child: Text(
                        '$i',
                        style: context.text.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    title: Text(
                      '${h.hDay} ${HijriTools.monthName(context, h.hMonth)} ${h.hYear}',
                    ),
                    subtitle: rulings.isEmpty
                        ? null
                        : Text(rulings.map((r) => r.$1).join(' · ')),
                    trailing: prohibited
                        ? const Icon(Icons.block)
                        : Checkbox(
                            value: fasted,
                            onChanged: (v) async {
                              await context.read<AppDatabase>().upsert(
                                'worship_log',
                                {
                                  'day': key,
                                  'key': 'fast',
                                  'value': v == true ? 1 : 0,
                                },
                              );
                              _load();
                            },
                          ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
