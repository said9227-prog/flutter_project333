import 'package:hijri/hijri_calendar.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_localization.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';

/// Hijri <-> Gregorian helpers based on the Umm al-Qura table shipped with the
/// `hijri` package. These are *calculated* dates.
class HijriTools {
  HijriTools._();

  static const List<String> monthsAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];
  static const List<String> monthsEn = [
    'Muharram',
    'Safar',
    "Rabi' al-Awwal",
    "Rabi' al-Thani",
    'Jumada al-Ula',
    'Jumada al-Akhira',
    'Rajab',
    "Sha'ban",
    'Ramadan',
    'Shawwal',
    "Dhul Qa'dah",
    'Dhul Hijjah',
  ];

  static HijriCalendar fromGregorian(DateTime d) =>
      HijriCalendar.fromDate(DateTime(d.year, d.month, d.day, 12));

  static DateTime toGregorian(int y, int m, int d) {
    if (y < 1356 || y > 1500 || m < 1 || m > 12 || d < 1 || d > 30) {
      throw RangeError('Hijri date is outside the Umm al-Qura table.');
    }
    final cal = HijriCalendar()
      ..hYear = y
      ..hMonth = m
      ..hDay = d;
    if (!cal.isValid()) {
      throw ArgumentError('Invalid Hijri date: $y-$m-$d');
    }
    final g = cal.hijriToGregorian(y, m, d);
    return DateTime(g.year, g.month, g.day);
  }

  static int monthLength(int y, int m) {
    final first = toGregorian(y, m, 1);
    if (y == 1500 && m == 12) {
      final cal = HijriCalendar()
        ..hYear = y
        ..hMonth = m
        ..hDay = 1;
      return cal.lengthOfMonth;
    }
    final next = m == 12
        ? toGregorian(y + 1, 1, 1)
        : toGregorian(y, m + 1, 1);
    return next.difference(first).inDays;
  }

  static String monthName(BuildContext context, int m) =>
      context.tr(monthsAr[m - 1], monthsEn[m - 1]);
}

class IslamicEvent {
  const IslamicEvent(
    this.ar,
    this.en,
    this.month,
    this.day, {
    this.endDay,
    this.note,
  });
  final String ar;
  final String en;
  final int month;
  final int day;
  final int? endDay;
  final String? note;
}

const List<IslamicEvent> islamicEvents = [
  IslamicEvent('رأس السنة الهجرية', 'Islamic New Year', 1, 1),
  IslamicEvent(
    'عاشوراء',
    'Day of Ashura',
    10,
    1,
    note:
        'يُستحب صيام التاسع والعاشر · Fasting the 9th and 10th is recommended',
  ),
  IslamicEvent(
    'بداية رمضان',
    'Start of Ramadan',
    9,
    1,
    note:
        'يثبت بالرؤية أو إكمال العدة · Established by moon sighting or completing 30 days',
  ),
  IslamicEvent(
    'العشر الأواخر (ليلة القدر)',
    'Last ten nights (Laylat al-Qadr)',
    9,
    21,
    endDay: 30,
    note:
        'تُلتمس في الأوتار؛ لا يُجزم بليلة معينة · Sought in the odd nights; no night is stated with certainty',
  ),
  IslamicEvent('عيد الفطر', 'Eid al-Fitr', 10, 1),
  IslamicEvent('يوم عرفة', 'Day of Arafah', 12, 9),
  IslamicEvent('عيد الأضحى', 'Eid al-Adha', 12, 10),
  IslamicEvent('أيام التشريق', 'Days of Tashreeq', 12, 11, endDay: 13),
];

class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key});

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  late int _year;
  late int _month;
  DateTime _gregorianPick = DateTime.now();
  int _hy = 1447;
  int _hm = 1;
  int _hd = 1;

  @override
  void initState() {
    super.initState();
    final h = HijriTools.fromGregorian(DateTime.now());
    _year = _hy = h.hYear;
    _month = _hm = h.hMonth;
    _hd = h.hDay;
  }

  void _shiftMonth(int delta) {
    var m = _month + delta;
    var y = _year;
    if (m > 12) {
      m = 1;
      y++;
    } else if (m < 1) {
      m = 12;
      y--;
    }
    if (y < 1356 || y > 1500) return;
    setState(() {
      _month = m;
      _year = y;
      final maxDay = HijriTools.monthLength(y, m);
      if (_hd > maxDay) _hd = maxDay;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final h = HijriTools.fromGregorian(today);
    final length = HijriTools.monthLength(_year, _month);
    final first = HijriTools.toGregorian(_year, _month, 1);
    final offset = first.weekday % 7; // Sunday-first grid
    final conv = HijriTools.fromGregorian(_gregorianPick);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('التقويم الهجري', 'Hijri calendar')),
      ),
      body: PageList(
        children: [
          HeroPanel(
            child: Column(
              children: [
                Text(
                  '${h.hDay} ${HijriTools.monthName(context, h.hMonth)} ${h.hYear} ${context.tr('هـ', 'AH')}',
                  style: context.text.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${today.year}-${two(today.month)}-${two(today.day)}',
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          NoticeBanner(
            context.tr(
              'التواريخ هنا محسوبة (تقويم أم القرى) وليست إعلاناً رسمياً. بداية الشهور الشرعية (رمضان والعيدين) تثبت بالرؤية أو إعلان الجهة الرسمية في بلدك، وقد تختلف يوماً بين الدول. لا تعتمد هذه التواريخ كإعلان ديني مؤكد.',
              'Dates here are calculated (Umm al-Qura), not official announcements. The start of Ramadan and the Eids is established by moon sighting or your country\'s official announcement and can differ by a day between regions. Do not treat these as confirmed religious announcements.',
            ),
            kind: NoticeKind.warning,
          ),
          SectionHeader(context.tr('الشهر', 'Month')),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _shiftMonth(-1),
              ),
              Expanded(
                child: Center(
                  child: Text(
                    '${HijriTools.monthName(context, _month)} $_year',
                    style: context.text.titleMedium,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _shiftMonth(1),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final cellWidth = (constraints.maxWidth - 12) / 7;
              return Wrap(
                children: [
                  for (final label in context.isAr
                      ? ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س']
                      : ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                    SizedBox(
                      width: cellWidth,
                      height: 34,
                      child: Center(
                        child: Text(label, style: context.text.labelMedium),
                      ),
                    ),
                  for (var i = 0; i < offset; i++)
                    SizedBox(width: cellWidth, height: 52),
                  for (var d = 1; d <= length; d++)
                    Builder(
                      builder: (context) {
                        final g = HijriTools.toGregorian(_year, _month, d);
                        final isToday = g.year == today.year &&
                            g.month == today.month && g.day == today.day;
                        final white = d >= 13 && d <= 15;
                        return Container(
                          width: cellWidth - 2,
                          height: 48,
                          margin: const EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            color: isToday
                                ? context.cs.primary
                                : (white ? context.cs.primaryContainer : null),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: context.cs.outlineVariant.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$d', style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: isToday ? context.cs.onPrimary : null,
                              )),
                              Text('${g.day}/${g.month}', style: TextStyle(
                                fontSize: 9,
                                color: isToday ? context.cs.onPrimary : context.cs.outline,
                              )),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              context.tr(
                'الأيام البيض (13-15) مظللة.',
                'The White Days (13-15) are shaded.',
              ),
              style: context.text.bodySmall,
            ),
          ),
          SectionHeader(
            context.tr(
              'المناسبات الإسلامية (محسوبة)',
              'Islamic events (calculated)',
            ),
          ),
          for (final e in islamicEvents) _eventTile(context, e, h.hYear, today),
          SectionHeader(
            context.tr('الأيام البيض هذا الشهر', 'White Days this month'),
          ),
          AppCard(
            child: Text(
              [
                for (var d = 13; d <= 15; d++)
                  '$d ${HijriTools.monthName(context, h.hMonth)} = ${_fmt(HijriTools.toGregorian(h.hYear, h.hMonth, d))}',
              ].join('\n'),
            ),
          ),
          SectionHeader(context.tr('تحويل التاريخ', 'Date converter')),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('ميلادي ← هجري', 'Gregorian → Hijri'),
                  style: context.text.titleSmall,
                ),
                Row(
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today),
                      label: Text(_fmt(_gregorianPick)),
                      onPressed: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _gregorianPick,
                          firstDate: DateTime(1937),
                          lastDate: DateTime(2076),
                        );
                        if (d != null) setState(() => _gregorianPick = d);
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${conv.hDay} ${HijriTools.monthName(context, conv.hMonth)} ${conv.hYear}',
                        style: context.text.titleSmall,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Text(
                  context.tr('هجري ← ميلادي', 'Hijri → Gregorian'),
                  style: context.text.titleSmall,
                ),
                Row(
                  children: [
                    DropdownButton<int>(
                      value: _hd,
                      items: [
                        for (var i = 1; i <= 30; i++)
                          DropdownMenuItem(value: i, child: Text('$i')),
                      ],
                      onChanged: (v) => setState(() => _hd = v!),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: _hm,
                      items: [
                        for (var i = 1; i <= 12; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(HijriTools.monthName(context, i)),
                          ),
                      ],
                      onChanged: (v) => setState(() => _hm = v!),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<int>(
                      value: _hy,
                      items: [
                        for (var i = 1356; i <= 1500; i++)
                          DropdownMenuItem(value: i, child: Text('$i')),
                      ],
                      onChanged: (v) => setState(() => _hy = v!),
                    ),
                  ],
                ),
                Text(
                  '= ${_fmt(HijriTools.toGregorian(_hy, _hm, _hd.clamp(1, HijriTools.monthLength(_hy, _hm))))}',
                  style: context.text.titleSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _fmt(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

  Widget _eventTile(
    BuildContext context,
    IslamicEvent e,
    int hYear,
    DateTime today,
  ) {
    var start = HijriTools.toGregorian(hYear, e.month, e.day);
    var y = hYear;
    final requestedEndDay = e.endDay ?? e.day;
    var actualEndDay = requestedEndDay.clamp(
      1,
      HijriTools.monthLength(hYear, e.month),
    );
    var end = HijriTools.toGregorian(hYear, e.month, actualEndDay);
    if (end.isBefore(DateTime(today.year, today.month, today.day))) {
      y = hYear + 1;
      start = HijriTools.toGregorian(y, e.month, e.day);
      actualEndDay = requestedEndDay.clamp(
        1,
        HijriTools.monthLength(y, e.month),
      );
      end = HijriTools.toGregorian(y, e.month, actualEndDay);
    }
    final daysLeft = start
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(context.tr(e.ar, e.en)),
        subtitle: Text(
          '${e.day}${e.endDay != null ? '-$actualEndDay' : ''} ${HijriTools.monthName(context, e.month)} $y\n${_fmt(start)}${e.endDay != null ? ' → ${_fmt(end)}' : ''}${e.note != null ? '\n${e.note}' : ''}',
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              daysLeft <= 0 ? context.tr('الآن', 'Now') : '$daysLeft',
              style: context.text.titleMedium,
            ),
            if (daysLeft > 0)
              Text(context.tr('يوم', 'days'), style: context.text.labelSmall),
          ],
        ),
      ),
    );
  }
}
