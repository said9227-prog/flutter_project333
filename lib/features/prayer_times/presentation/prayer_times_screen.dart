import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../app/app_router.dart';
import '../../../core/utilities/formatters.dart';
import '../../../core/utilities/timezones.dart';
import '../../../core/widgets/countdown.dart';
import '../../../core/widgets/ui.dart';
import '../../settings/settings_controller.dart';
import '../domain/prayer_models.dart';
import 'prayer_controller.dart';

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  int _dayOffset = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final h24 = context.watch<SettingsController>().use24h;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('مواقيت الصلاة', 'Prayer times')),
        actions: [
          IconButton(
            tooltip: context.tr('الإعدادات', 'Settings'),
            icon: const Icon(Icons.tune),
            onPressed: () =>
                Navigator.pushNamed(context, Routes.prayerSettings),
          ),
        ],
      ),
      body: !c.hasLocation
          ? EmptyState(
              icon: Icons.location_searching,
              message: context.tr(
                'اختر موقعك لحساب مواقيت الصلاة في أي مكان في العالم. يمكنك استخدام GPS أو إدخال المدينة أو الإحداثيات يدوياً.',
                'Choose your location to calculate prayer times anywhere in the world. Use GPS, search a city, or enter coordinates manually.',
              ),
              actionLabel: context.tr('تحديد الموقع', 'Set location'),
              onAction: () => Navigator.pushNamed(context, Routes.locations),
            )
          : _body(context, c, h24),
    );
  }

  Widget _body(BuildContext context, PrayerController c, bool h24) {
    final loc = c.location!;
    final day = c.locationToday.add(Duration(days: _dayOffset));
    final times = _dayOffset == 0 ? c.today : c.timesFor(day);
    final next = _dayOffset == 0 ? c.nextPrayer() : null;
    return PageList(
      children: [
        AppCard(
          onTap: () => Navigator.pushNamed(context, Routes.locations),
          child: Row(
            children: [
              Icon(
                loc.isGps ? Icons.my_location : Icons.place_outlined,
                color: context.cs.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.name,
                      style: context.text.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${loc.latitude.toStringAsFixed(4)}, ${loc.longitude.toStringAsFixed(4)} · ${loc.timezone}',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (next != null)
          HeroPanel(
            child: Column(
              children: [
                Text(
                  context.tr('الصلاة القادمة', 'Next prayer'),
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(next.name.ar, next.name.en),
                  style: context.text.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Countdown(
                  target: next.at,
                  style: context.text.displaySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w300,
                  ),
                  onDone: () => c.refreshIfDayChanged(),
                ),
                Text(
                  formatClock(
                    TimeZones.toZone(next.at, loc.timezone),
                    h24: h24,
                  ),
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => _dayOffset--),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Center(
                child: Text(
                  '${day.year}-${two(day.month)}-${two(day.day)}',
                  style: context.text.titleMedium,
                ),
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _dayOffset++),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (times == null)
          NoticeBanner(
            c.error ?? context.tr('تعذر الحساب.', 'Calculation failed.'),
            kind: NoticeKind.warning,
          )
        else ...[
          if (!times.valid)
            NoticeBanner(
              context.tr(
                'لم تُعرض أوقات صالحة لهذا اليوم في هذا الموقع. جرّب قاعدة خطوط العرض العالية أو راجع الجهة المحلية.',
                'No valid times could be produced for this day at this latitude. Try another high-latitude rule or check with your local authority.',
              ),
              kind: NoticeKind.warning,
            ),
          for (final p in PrayerName.values)
            if (times.times[p] != null)
              _PrayerRow(
                prayer: p,
                time: times.localAt(p)!,
                h24: h24,
                current:
                    _dayOffset == 0 && times.currentAt(DateTime.now()) == p,
                isNext: next?.name == p,
                adjustment: c.settings.adjustmentFor(p),
              ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoRow(
                  context.tr('المصدر', 'Source'),
                  context.tr(
                    'حساب فلكي محلي (بدون إنترنت)',
                    'Local astronomical calculation (offline)',
                  ),
                ),
                InfoRow(context.tr('الطريقة', 'Method'), times.methodLabel),
                InfoRow(
                  context.tr('المنطقة الزمنية', 'Time zone'),
                  loc.timezone,
                ),
                if (times.highLatitudeNote != null)
                  InfoRow(
                    context.tr('خطوط العرض العالية', 'High latitude'),
                    times.highLatitudeNote!,
                  ),
                if (loc.elevation != null)
                  InfoRow(
                    context.tr('الارتفاع', 'Elevation'),
                    '${loc.elevation!.toStringAsFixed(0)} m (${context.tr('للعرض فقط', 'display only')})',
                  ),
              ],
            ),
          ),
          for (final w in times.warnings) ...[
            const SizedBox(height: 8),
            NoticeBanner(w, kind: NoticeKind.warning),
          ],
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.fact_check_outlined, size: 18),
              label: Text(context.tr('نظام دقة المواقيت', 'Accuracy system')),
              onPressed: () =>
                  Navigator.pushNamed(context, Routes.prayerAccuracy),
            ),
            ActionChip(
              avatar: const Icon(Icons.notifications_active_outlined, size: 18),
              label: Text(context.tr('تنبيهات الصلاة', 'Prayer alerts')),
              onPressed: () =>
                  Navigator.pushNamed(context, Routes.prayerNotifications),
            ),
            ActionChip(
              avatar: const Icon(Icons.explore_outlined, size: 18),
              label: Text(context.tr('القبلة', 'Qibla')),
              onPressed: () => Navigator.pushNamed(context, Routes.qibla),
            ),
            ActionChip(
              avatar: const Icon(Icons.mosque_outlined, size: 18),
              label: Text(context.tr('وضع المسجد', 'Mosque mode')),
              onPressed: () => Navigator.pushNamed(context, Routes.mosqueMode),
            ),
          ],
        ),
      ],
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.prayer,
    required this.time,
    required this.h24,
    required this.current,
    required this.isNext,
    required this.adjustment,
  });

  final PrayerName prayer;
  final DateTime time;
  final bool h24;
  final bool current;
  final bool isNext;
  final int adjustment;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        color: current ? cs.primaryContainer : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(prayer.icon, color: prayer.isPrayer ? cs.primary : cs.outline),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(prayer.ar, prayer.en),
                    style: context.text.titleMedium?.copyWith(
                      fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (adjustment != 0)
                    Text(
                      context.tr(
                        'تعديل يدوي: $adjustment د',
                        'Manual adjustment: $adjustment min',
                      ),
                      style: context.text.bodySmall,
                    ),
                ],
              ),
            ),
            if (isNext)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 10),
                child: Icon(
                  Icons.arrow_circle_right_outlined,
                  color: cs.tertiary,
                  size: 20,
                ),
              ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                formatClock(time, h24: h24),
                style: context.text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
