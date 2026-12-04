import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/storage/app_database.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import '../daily_worship/daily_worship_screen.dart';
import '../quran/data/quran_repository.dart';

/// Weekly / monthly worship reports and Quran completion progress. Private by
/// design: no sharing, no ranking, no judgement.
class WorshipTrackerScreen extends StatefulWidget {
  const WorshipTrackerScreen({super.key});

  @override
  State<WorshipTrackerScreen> createState() => _WorshipTrackerScreenState();
}

class _WorshipTrackerScreenState extends State<WorshipTrackerScreen> {
  int _days = 7;
  Map<String, Map<String, int>> _byDay = {};
  int _totalPages = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = context.read<AppDatabase>();
    final since = dayKey(DateTime.now().subtract(Duration(days: _days - 1)));
    final rows = await db.raw.query(
      'worship_log',
      where: "day >= ? AND day NOT LIKE 'ramadan%'",
      whereArgs: [since],
    );
    final map = <String, Map<String, int>>{};
    for (final r in rows) {
      (map[r['day'] as String] ??= {})[r['key'] as String] = r['value'] as int;
    }
    final total = await db.raw.rawQuery(
      "SELECT COALESCE(SUM(value),0) AS c FROM worship_log WHERE key = 'quran_pages'",
    );
    if (!mounted) return;
    setState(() {
      _byDay = map;
      _totalPages = (total.first['c'] as num).toInt();
    });
  }

  int _sum(String key) => _byDay.values.fold(0, (a, d) => a + (d[key] ?? 0));

  @override
  Widget build(BuildContext context) {
    final prayersDone = WorshipKeys.prayers.fold<int>(0, (a, p) => a + _sum(p));
    final possible = _days * 5;
    final jamaah = WorshipKeys.prayers.fold<int>(
      0,
      (a, p) => a + _sum('${WorshipKeys.jamaah}$p'),
    );
    final khatm = (_totalPages / QuranRepository.pageCount).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('متابعة العبادات', 'Worship tracker')),
        actions: [
          IconButton(
            icon: const Icon(Icons.today),
            onPressed: () => Navigator.pushNamed(context, Routes.dailyWorship),
          ),
        ],
      ),
      body: PageList(
        children: [
          SegmentedButton<int>(
            segments: [
              ButtonSegment(
                value: 7,
                label: Text(context.tr('أسبوعي', 'Weekly')),
              ),
              ButtonSegment(
                value: 30,
                label: Text(context.tr('شهري', 'Monthly')),
              ),
            ],
            selected: {_days},
            onSelectionChanged: (s) {
              setState(() => _days = s.first);
              _load();
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: context.tr('الصلوات المسجلة', 'Prayers logged'),
                  value: '$prayersDone/$possible',
                  icon: Icons.mosque_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: context.tr('في جماعة', 'In congregation'),
                  value: '$jamaah',
                  icon: Icons.groups_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: context.tr('صفحات القرآن', 'Quran pages'),
                  value: '${_sum(WorshipKeys.quranPages)}',
                  icon: Icons.menu_book_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: context.tr('آيات محفوظة', 'Ayahs memorized'),
                  value: '${_sum(WorshipKeys.memorization)}',
                  icon: Icons.verified_outlined,
                ),
              ),
            ],
          ),
          SectionHeader(context.tr('الأيام', 'Days')),
          AppCard(
            child: SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = _days - 1; i >= 0; i--)
                    if (_days == 7 || i < 30)
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final d = DateTime.now().subtract(
                              Duration(days: i),
                            );
                            final n = WorshipKeys.prayers
                                .where((p) => (_byDay[dayKey(d)]?[p] ?? 0) > 0)
                                .length;
                            return Tooltip(
                              message: '${dayKey(d)}: $n/5',
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    height: 6 + 80 * n / 5,
                                    margin: EdgeInsets.symmetric(
                                      horizontal: _days == 7 ? 6 : 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.cs.primary.withValues(
                                        alpha: n == 0 ? 0.15 : 1,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                  if (_days == 7)
                                    Text(
                                      '${d.day}',
                                      style: context.text.labelSmall,
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                ],
              ),
            ),
          ),
          SectionHeader(context.tr('ختمة القرآن', 'Quran completion')),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_totalPages / ${QuranRepository.pageCount} ${context.tr('صفحة', 'pages')} (${(khatm * 100).toStringAsFixed(1)}%)',
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: khatm,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          NoticeBanner(
            context.tr(
              'هذه الأرقام لتنظيم عبادتك الشخصية فقط. لا حكم على إيمانك، ولا ترتيب علني، وبياناتك محلية.',
              'These numbers only help you organise personal worship. They judge nobody\'s faith, there is no public ranking, and the data is local.',
            ),
          ),
        ],
      ),
    );
  }
}
