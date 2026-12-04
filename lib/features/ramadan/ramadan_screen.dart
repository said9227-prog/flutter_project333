import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/storage/app_database.dart';
import '../../core/utilities/formatters.dart';
import '../../core/utilities/timezones.dart';
import '../../core/widgets/countdown.dart';
import '../../core/widgets/ui.dart';
import '../hijri_calendar/hijri_calendar_screen.dart';
import '../prayer_times/domain/prayer_models.dart';
import '../prayer_times/presentation/prayer_controller.dart';
import '../quran/data/quran_repository.dart';
import '../settings/settings_controller.dart';

/// Ramadan companion: imsak/iftar countdowns, Quran completion plan, taraweeh
/// and night-prayer tracking, last ten nights and Zakat al-Fitr information.
class RamadanScreen extends StatefulWidget {
  const RamadanScreen({super.key});

  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  Set<String> _done = {};

  String get _bucket =>
      'ramadan${HijriTools.fromGregorian(DateTime.now()).hYear}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await context.read<AppDatabase>().rows(
      'worship_log',
      where: 'day = ?',
      args: [_bucket],
    );
    if (mounted) {
      setState(
        () => _done = {
          for (final r in rows)
            if (r['value'] == 1) r['key'] as String,
        },
      );
    }
  }

  Future<void> _toggle(String key) async {
    final on = !_done.contains(key);
    await context.read<AppDatabase>().upsert('worship_log', {
      'day': _bucket,
      'key': key,
      'value': on ? 1 : 0,
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final h24 = context.watch<SettingsController>().use24h;
    final h = HijriTools.fromGregorian(DateTime.now());
    final inRamadan = h.hMonth == 9;
    final loc = c.location;
    final today = c.today;
    final now = DateTime.now();

    DateTime? fajr = today?.at(PrayerName.fajr);
    DateTime? maghrib = today?.at(PrayerName.maghrib);
    DateTime? imsak = fajr?.subtract(const Duration(minutes: 10));
    String nextLabel = '';
    DateTime? target;
    if (today != null && maghrib != null && now.isBefore(maghrib)) {
      if (imsak != null && now.isBefore(imsak)) {
        nextLabel = context.tr('الإمساك (السحور ينتهي)', 'Imsak (Suhoor ends)');
        target = imsak;
      } else {
        nextLabel = context.tr('الإفطار', 'Iftar');
        target = maghrib;
      }
    } else if (loc != null) {
      final tomorrow = c.timesFor(c.locationToday.add(const Duration(days: 1)));
      final f = tomorrow?.at(PrayerName.fajr);
      if (f != null) {
        target = f.subtract(const Duration(minutes: 10));
        nextLabel = context.tr('الإمساك غداً', 'Tomorrow\'s Imsak');
      }
    }
    final repo = context.read<QuranRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('رمضان', 'Ramadan'))),
      body: PageList(
        children: [
          HeroPanel(
            child: Column(
              children: [
                Text(
                  inRamadan
                      ? '${context.tr('رمضان - اليوم', 'Ramadan - day')} ${h.hDay}'
                      : context.tr(
                          'رمضان ${h.hMonth < 9 ? h.hYear : h.hYear + 1} هـ (محسوب)',
                          'Ramadan ${h.hMonth < 9 ? h.hYear : h.hYear + 1} AH (calculated)',
                        ),
                  style: context.text.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (!inRamadan)
                  Builder(
                    builder: (context) {
                      final y = h.hMonth < 9 ? h.hYear : h.hYear + 1;
                      final start = HijriTools.toGregorian(y, 9, 1);
                      final d = start
                          .difference(DateTime(now.year, now.month, now.day))
                          .inDays;
                      return Text(
                        context.tr(
                          'يبدأ تقريباً بعد $d يوم (${start.year}-${two(start.month)}-${two(start.day)}) وفق الحساب، والرؤية هي المعتمدة',
                          'Starts in about $d days (${start.year}-${two(start.month)}-${two(start.day)}) by calculation; sighting is authoritative',
                        ),
                        style: const TextStyle(color: Colors.white70),
                        textAlign: TextAlign.center,
                      );
                    },
                  ),
                const SizedBox(height: 12),
                if (target == null)
                  Text(
                    context.tr(
                      'حدّد موقعك لعرض أوقات الإفطار والإمساك',
                      'Set your location to see iftar and imsak',
                    ),
                    style: const TextStyle(color: Colors.white70),
                  )
                else ...[
                  Text(
                    nextLabel,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  Countdown(
                    target: target,
                    style: context.text.displayMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w300,
                    ),
                    onDone: c.refreshIfDayChanged,
                  ),
                ],
                if (imsak != null && maghrib != null && loc != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${context.tr('الإمساك', 'Imsak')} ${formatClock(TimeZones.toZone(imsak, loc.timezone), h24: h24)}  ·  ${context.tr('الفجر', 'Fajr')} ${formatClock(TimeZones.toZone(fajr!, loc.timezone), h24: h24)}  ·  ${context.tr('الإفطار', 'Iftar')} ${formatClock(TimeZones.toZone(maghrib, loc.timezone), h24: h24)}',
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          NoticeBanner(
            context.tr(
              'الإمساك هنا احتياط قبل الفجر بـ 10 دقائق (وقت الصيام يبدأ بالفجر الصادق). الإفطار عند أذان المغرب المحسوب.',
              'Imsak here is a precaution 10 minutes before Fajr (the fast begins at true dawn). Iftar is at the calculated Maghrib.',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.alarm, size: 18),
                label: Text(context.tr('تذكير السحور', 'Suhoor reminder')),
                onPressed: () =>
                    Navigator.pushNamed(context, Routes.prayerNotifications),
              ),
              ActionChip(
                avatar: const Icon(Icons.auto_awesome, size: 18),
                label: Text(context.tr('أذكار رمضان', 'Ramadan adhkar')),
                onPressed: () => Navigator.pushNamed(context, Routes.adhkar),
              ),
              ActionChip(
                avatar: const Icon(Icons.calculate_outlined, size: 18),
                label: Text(context.tr('حاسبة الزكاة', 'Zakat calculator')),
                onPressed: () => Navigator.pushNamed(context, Routes.zakat),
              ),
            ],
          ),
          SectionHeader(context.tr('دعاء الإفطار', 'Iftar dua')),
          AppCard(
            child: Column(
              children: [
                const Text(
                  'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 24,
                    height: 2,
                  ),
                ),
                Text(
                  '${context.tr('المصدر', 'Source')}: Abu Dawud 2357',
                  style: context.text.labelSmall,
                ),
              ],
            ),
          ),
          SectionHeader(
            context.tr(
              'خطة ختم القرآن (جزء كل يوم)',
              'Quran completion plan (one juz per day)',
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_done.where((k) => k.startsWith('juz')).length}/30 ${context.tr('أجزاء', 'juz')}',
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: _done.where((k) => k.startsWith('juz')).length / 30,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var j = 1; j <= 30; j++)
                      FilterChip(
                        label: Text('$j'),
                        selected: _done.contains('juz$j'),
                        tooltip: repo.isLoaded
                            ? repo.surah(repo.firstAyahOfJuz(j).surah).nameAr
                            : null,
                        onSelected: (_) => _toggle('juz$j'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(
            context.tr('التراويح وقيام الليل', 'Taraweeh & night prayer'),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('التراويح', 'Taraweeh'),
                  style: context.text.titleSmall,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var d = 1; d <= 30; d++)
                      FilterChip(
                        label: Text('$d'),
                        selected: _done.contains('taraweeh$d'),
                        onSelected: (_) => _toggle('taraweeh$d'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('قيام الليل', 'Night prayer'),
                  style: context.text.titleSmall,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var d = 1; d <= 30; d++)
                      FilterChip(
                        label: Text('$d'),
                        selected: _done.contains('qiyam$d'),
                        onSelected: (_) => _toggle('qiyam$d'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(
            context.tr(
              'العشر الأواخر وليلة القدر',
              'Last ten nights & Laylat al-Qadr',
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (repo.isLoaded)
                  Text(
                    repo.refText('97:1-5'),
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 22,
                      height: 2,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  context.tr(
                    'قال النبي ﷺ: «تحرَّوا ليلة القدر في الوتر من العشر الأواخر من رمضان» (البخاري 2017). لا يُجزم بليلة معيّنة، فاجتهد في الليالي كلها وخاصة الوتر: 21 و23 و25 و27 و29.',
                    'The Prophet (peace be upon him) said: "Seek Laylat al-Qadr in the odd nights of the last ten nights of Ramadan" (Al-Bukhari 2017). No single night is stated with certainty, so strive in all of them, especially the odd nights: 21, 23, 25, 27 and 29.',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 22,
                    color: context.cs.primary,
                  ),
                ),
                Text(
                  '${context.tr('المصدر', 'Source')}: Tirmidhi 3513, Ibn Majah 3850',
                  style: context.text.labelSmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final n in [21, 22, 23, 24, 25, 26, 27, 28, 29, 30])
                      Chip(
                        label: Text('$n'),
                        backgroundColor: n.isOdd && n < 30
                            ? context.cs.primaryContainer
                            : null,
                      ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('زكاة الفطر', 'Zakat al-Fitr')),
          NoticeBanner(
            context.tr(
              'فرضها النبي ﷺ صاعاً من طعام على كل مسلم (البخاري 1503، مسلم 984)، وتُخرج قبل صلاة العيد. مقدار الصاع بالوزن يختلف بنوع الطعام (يُذكر عادة نحو 2.5-3 كغ)، والجمهور على إخراجها طعاماً بينما أجاز الحنفية القيمة. اسأل جهة الإفتاء المحلية عن المقدار المعتمد.',
              'The Prophet (peace be upon him) prescribed one sa\' of food per Muslim (Al-Bukhari 1503, Muslim 984), given before the Eid prayer. The weight of a sa\' depends on the food (commonly about 2.5-3 kg); the majority give food while the Hanafi school permits its value. Ask your local fatwa authority for the accepted amount.',
            ),
          ),
        ],
      ),
    );
  }
}
