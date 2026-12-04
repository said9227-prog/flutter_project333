import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_features.dart';
import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/services/content_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/utilities/formatters.dart';
import '../../core/utilities/timezones.dart';
import '../../core/widgets/countdown.dart';
import '../../core/widgets/ui.dart';
import '../daily_worship/daily_worship_screen.dart';
import '../hijri_calendar/hijri_calendar_screen.dart';
import '../islamic_radio/radio_controller.dart';
import '../prayer_times/domain/prayer_models.dart';
import '../prayer_times/presentation/prayer_controller.dart';
import '../quran/data/quran_repository.dart';
import '../quran/presentation/quran_controller.dart';
import '../quran/presentation/quran_home_screen.dart';
import '../settings/settings_controller.dart';
import 'main_shell.dart';

/// ALOUNI DAILY ISLAMIC CENTER: next prayer, calendar, Quran reading, daily
/// dhikr, goals, favourite radio and shortcuts to every feature.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final settings = context.watch<SettingsController>();
    final quran = context.watch<QuranController>();
    final radio = context.watch<RadioController>();
    final now = DateTime.now();
    final h = HijriTools.fromGregorian(now);
    final next = c.nextPrayer();
    final loc = c.location;
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('العوني', 'ALOUNI'),
              style: context.text.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.cs.primary,
              ),
            ),
            Text(
              '${h.hDay} ${HijriTools.monthName(context, h.hMonth)} ${h.hYear} · ${now.year}-${two(now.month)}-${two(now.day)}',
              style: context.text.labelSmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.pushNamed(context, Routes.search),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.pushNamed(context, Routes.settings),
          ),
        ],
      ),
      body: PageList(
        children: [
          if (c.travelMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: NoticeBanner(
                c.travelMessage!,
                kind: NoticeKind.success,
                icon: Icons.flight_takeoff,
              ),
            ),
          HeroPanel(
            child: next == null || loc == null
                ? Column(
                    children: [
                      const Icon(
                        Icons.location_searching,
                        color: Colors.white,
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.tr(
                          'حدّد موقعك لعرض مواقيت الصلاة في أي مكان في العالم',
                          'Set your location to see prayer times anywhere in the world',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                        onPressed: () =>
                            Navigator.pushNamed(context, Routes.locations),
                        child: Text(context.tr('تحديد الموقع', 'Set location')),
                      ),
                    ],
                  )
                : InkWell(
                    onTap: () =>
                        Navigator.pushNamed(context, Routes.prayerTimes),
                    child: Column(
                      children: [
                        Text(
                          '${context.tr('الصلاة القادمة', 'Next prayer')} · ${loc.name}',
                          style: const TextStyle(color: Colors.white70),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr(next.name.ar, next.name.en),
                          style: context.text.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Countdown(
                          target: next.at,
                          style: context.text.displaySmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w300,
                          ),
                          onDone: c.refreshIfDayChanged,
                        ),
                        const SizedBox(height: 10),
                        if (c.today != null)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              for (final p in PrayerName.obligatory)
                                Column(
                                  children: [
                                    Text(
                                      context.tr(p.ar, p.en),
                                      style: TextStyle(
                                        color: p == next.name
                                            ? Colors.white
                                            : Colors.white60,
                                        fontSize: 12,
                                        fontWeight: p == next.name
                                            ? FontWeight.w700
                                            : FontWeight.w400,
                                      ),
                                    ),
                                    Text(
                                      formatClock(
                                        TimeZones.toZone(
                                          c.today!.times[p]!,
                                          loc.timezone,
                                        ),
                                        h24: settings.use24h,
                                      ),
                                      style: TextStyle(
                                        color: p == next.name
                                            ? Colors.amberAccent
                                            : Colors.white,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _QuranCard(quran: quran)),
              const SizedBox(width: 12),
              Expanded(child: _GoalsCard()),
            ],
          ),
          const SizedBox(height: 12),
          const _DhikrCard(),
          const SizedBox(height: 12),
          _RadioCard(radio: radio),
          SectionHeader(context.tr('كل الميزات', 'All features')),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 110,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.95,
            ),
            itemCount: appFeatures.length,
            itemBuilder: (context, i) {
              final f = appFeatures[i];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.pushNamed(context, f.route),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: context.cs.primaryContainer,
                      child: Icon(f.icon, size: 22, color: context.cs.primary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr(f.ar, f.en),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelSmall,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const FeatureHub(
                    group: FeatureGroup.more,
                    titleAr: 'المزيد',
                    titleEn: 'More',
                  ),
                ),
              ),
              child: Text(context.tr('المزيد', 'More')),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuranCard extends StatelessWidget {
  const _QuranCard({required this.quran});
  final QuranController quran;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<QuranRepository>();
    final s = quran.lastSurah;
    return AppCard(
      onTap: () => s == null
          ? Navigator.pushNamed(context, Routes.quran)
          : QuranHomeScreen.openSurah(context, s, quran.lastAyah),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.menu_book, color: context.cs.primary),
          const SizedBox(height: 8),
          Text(
            context.tr('متابعة القراءة', 'Continue reading'),
            style: context.text.labelMedium,
          ),
          Text(
            s == null || !repo.isLoaded
                ? context.tr('ابدأ القراءة', 'Start reading')
                : '${repo.surah(s).nameAr} ${quran.lastAyah ?? 1}',
            style: context.text.titleMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            '${quran.bookmarks.length} ${context.tr('إشارة محفوظة', 'saved')}',
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _GoalsCard extends StatefulWidget {
  @override
  State<_GoalsCard> createState() => _GoalsCardState();
}

class _GoalsCardState extends State<_GoalsCard> {
  // Cached so the database is queried once, not on every rebuild.
  late final Future<List<Map<String, Object?>>> _rows = context
      .read<AppDatabase>()
      .rows('worship_log', where: 'day = ?', args: [dayKey(DateTime.now())]);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => Navigator.pushNamed(context, Routes.dailyWorship),
      child: FutureBuilder<List<Map<String, Object?>>>(
        future: _rows,
        builder: (context, snap) {
          final rows = snap.data ?? const [];
          final prayed = rows
              .where(
                (r) =>
                    WorshipKeys.prayers.contains(r['key']) && r['value'] == 1,
              )
              .length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.checklist, color: context.cs.primary),
              const SizedBox(height: 8),
              Text(
                context.tr('أهداف اليوم', "Today's goals"),
                style: context.text.labelMedium,
              ),
              Text(
                '$prayed/5 ${context.tr('صلوات', 'prayers')}',
                style: context.text.titleMedium,
              ),
              LinearProgressIndicator(value: prayed / 5),
            ],
          );
        },
      ),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  const _DhikrCard();

  @override
  Widget build(BuildContext context) {
    final day = DateTime.now().difference(DateTime(DateTime.now().year)).inDays;
    return FutureBuilder<Map<String, dynamic>>(
      future: context.read<ContentService>().adhkar(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final texts = <Map<String, dynamic>>[
          for (final cat in snap.data!['categories'] as List)
            for (final it in (cat as Map)['items'] as List)
              if ((it as Map)['ar'] != null) it as Map<String, dynamic>,
        ];
        final it = texts[day % texts.length];
        return AppCard(
          onTap: () => Navigator.pushNamed(context, Routes.adhkar),
          child: Column(
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome,
                    color: context.cs.tertiary,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    context.tr('ذكر اليوم', 'Daily dhikr'),
                    style: context.text.labelMedium,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                it['ar'] as String,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: 22,
                  height: 1.9,
                ),
              ),
              Text('${it['src']}', style: context.text.labelSmall),
            ],
          ),
        );
      },
    );
  }
}

class _RadioCard extends StatelessWidget {
  const _RadioCard({required this.radio});
  final RadioController radio;

  @override
  Widget build(BuildContext context) {
    final fav =
        radio.favoriteStations.firstOrNull ?? radio.stations.firstOrNull;
    return AppCard(
      onTap: () => Navigator.pushNamed(context, Routes.radio),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: context.cs.primaryContainer,
            child: Icon(Icons.radio, color: context.cs.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  radio.favoriteStations.isEmpty
                      ? context.tr('الإذاعة', 'Radio')
                      : context.tr('إذاعتك المفضلة', 'Your favorite radio'),
                  style: context.text.labelMedium,
                ),
                Text(
                  fav == null ? '-' : context.tr(fav.nameAr, fav.nameEn),
                  style: context.text.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (fav != null)
            IconButton.filled(
              icon: Icon(
                radio.isPlaying && radio.current?.id == fav.id
                    ? Icons.pause
                    : Icons.play_arrow,
              ),
              onPressed: () => radio.isPlaying && radio.current?.id == fav.id
                  ? radio.pause()
                  : radio.play(fav),
            ),
        ],
      ),
    );
  }
}
