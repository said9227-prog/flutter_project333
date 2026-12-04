import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/services/playback_service.dart';
import '../../core/utilities/formatters.dart';
import '../../core/utilities/geo_math.dart';
import '../../core/utilities/timezones.dart';
import '../../core/widgets/countdown.dart';
import '../../core/widgets/ui.dart';
import '../prayer_times/presentation/prayer_controller.dart';
import '../settings/settings_controller.dart';

/// ALOUNI MOSQUE MODE: a simplified screen for use inside the mosque.
class MosqueModeScreen extends StatefulWidget {
  const MosqueModeScreen({super.key});

  @override
  State<MosqueModeScreen> createState() => _MosqueModeScreenState();
}

class _MosqueModeScreenState extends State<MosqueModeScreen> {
  bool _quiet = false;

  Future<void> _toggleQuiet(bool v) async {
    setState(() => _quiet = v);
    if (v) await context.read<PlaybackService>().stop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final h24 = context.watch<SettingsController>().use24h;
    final next = c.nextPrayer();
    final loc = c.location;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('وضع المسجد', 'Mosque mode'))),
      body: loc == null || next == null
          ? EmptyState(
              icon: Icons.mosque_outlined,
              message: context.tr(
                'حدّد موقعك لعرض الصلاة القادمة.',
                'Set your location to show the next prayer.',
              ),
              actionLabel: context.tr('تحديد الموقع', 'Set location'),
              onAction: () => Navigator.pushNamed(context, Routes.locations),
            )
          : PageList(
              children: [
                HeroPanel(
                  padding: const EdgeInsets.symmetric(
                    vertical: 32,
                    horizontal: 20,
                  ),
                  child: Column(
                    children: [
                      Text(
                        context.tr(next.name.ar, next.name.en),
                        style: context.text.displaySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Countdown(
                        target: next.at,
                        style: context.text.displayLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w200,
                        ),
                        onDone: c.refreshIfDayChanged,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        formatClock(
                          TimeZones.toZone(next.at, loc.timezone),
                          h24: h24,
                        ),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  onTap: () => Navigator.pushNamed(context, Routes.qibla),
                  child: Row(
                    children: [
                      Icon(Icons.explore, color: context.cs.primary, size: 36),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final b = c.engine.qiblaBearing(
                              loc.latitude,
                              loc.longitude,
                            );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('اتجاه القبلة', 'Qibla'),
                                  style: context.text.titleMedium,
                                ),
                                Text(
                                  '${b.round()}° ${GeoMath.compassPoint(b)}',
                                  style: context.text.headlineSmall,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  secondary: const Icon(Icons.volume_off_outlined),
                  title: Text(context.tr('الوضع الهادئ', 'Quiet mode')),
                  subtitle: Text(
                    context.tr(
                      'يوقف أي تلاوة أو إذاعة جارية الآن. لضبط عدم الإزعاج للهاتف استخدم إعدادات النظام.',
                      'Stops any Quran or radio playback now. To silence the whole phone use the system Do Not Disturb setting.',
                    ),
                  ),
                  value: _quiet,
                  onChanged: _toggleQuiet,
                ),
                const SizedBox(height: 8),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('أوقات اليوم', "Today's times"),
                        style: context.text.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      if (c.today != null)
                        for (final p in c.today!.times.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(context.tr(p.key.ar, p.key.en)),
                                ),
                                Text(
                                  formatClock(
                                    TimeZones.toZone(p.value, loc.timezone),
                                    h24: h24,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => Navigator.pushNamed(context, Routes.mosques),
                  icon: const Icon(Icons.mosque_outlined),
                  label: Text(
                    context.tr(
                      'معلومات المساجد القريبة والمحفوظة',
                      'Nearby and saved mosque information',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
