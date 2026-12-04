import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../app/app_router.dart';
import '../../../core/services/content_service.dart';
import '../../../core/utilities/formatters.dart';
import '../../../core/utilities/geo_math.dart';
import '../../../core/utilities/timezones.dart';
import '../../../core/widgets/ui.dart';
import '../../settings/settings_controller.dart';
import '../domain/prayer_models.dart';
import 'prayer_controller.dart';

/// ALOUNI SMART TRAVEL + travel prayer information.
class TravelScreen extends StatelessWidget {
  const TravelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final s = context.watch<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('وضع السفر', 'Travel mode'))),
      body: PageList(
        children: [
          SwitchListTile(
            title: Text(context.tr('السفر الذكي', 'Smart travel')),
            subtitle: Text(
              context.tr(
                'عند فتح التطبيق يقارن آخر موقع معروف (دون تشغيل GPS) ومنطقة الجهاز الزمنية بإعداداتك، وإذا انتقلت أكثر من 40 كم أو تغيّرت المنطقة يعيد الحساب والجدولة.',
                'When the app opens it compares the last known position (without waking the GPS) and the device time zone with your settings; after a move over 40 km or a zone change it recalculates and reschedules.',
              ),
            ),
            value: s.smartTravel,
            onChanged: s.setSmartTravel,
          ),
          if (c.travelMessage != null)
            NoticeBanner(c.travelMessage!, kind: NoticeKind.success),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => Navigator.pushNamed(context, Routes.locations),
                icon: const Icon(Icons.my_location),
                label: Text(
                  context.tr('تحديث الموقع الآن', 'Update location now'),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, Routes.calculator),
                icon: const Icon(Icons.calculate_outlined),
                label: Text(
                  context.tr('حاسبة المواقيت', 'Prayer-time calculator'),
                ),
              ),
            ],
          ),
          SectionHeader(context.tr('الموقع الحالي', 'Current location')),
          AppCard(
            child: Column(
              children: [
                InfoRow(
                  context.tr('الموقع', 'Location'),
                  c.location?.name ?? '-',
                ),
                InfoRow(
                  context.tr('المنطقة الزمنية', 'Time zone'),
                  c.location == null
                      ? '-'
                      : '${c.location!.timezone} (${TimeZones.offsetLabel(c.location!.timezone)})',
                ),
              ],
            ),
          ),
          SectionHeader(
            context.tr('أحكام صلاة المسافر', 'Travel prayer rulings'),
          ),
          FutureBuilder<Map<String, dynamic>?>(
            future: context.read<ContentService>().topicById('fiqh_travel'),
            builder: (context, snap) {
              final t = snap.data;
              if (t == null) return const SizedBox.shrink();
              return Column(
                children: [
                  AppCard(
                    child: Text(
                      context.tr(
                        t['body_ar'] as String,
                        t['body_en'] as String,
                      ),
                      style: context.text.bodyLarge?.copyWith(height: 1.8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  NoticeBanner(
                    context.tr(t['diff_ar'] as String, t['diff_en'] as String),
                    icon: Icons.balance,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Calculates prayer times for any coordinates/date with the user's method,
/// without changing the active location.
class PrayerCalculatorScreen extends StatefulWidget {
  const PrayerCalculatorScreen({super.key});

  @override
  State<PrayerCalculatorScreen> createState() => _PrayerCalculatorScreenState();
}

class _PrayerCalculatorScreenState extends State<PrayerCalculatorScreen> {
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _tz = TextEditingController(text: 'UTC');
  DateTime _date = DateTime.now();
  DailyPrayerTimes? _result;
  String? _error;

  @override
  void dispose() {
    _lat.dispose();
    _lng.dispose();
    _tz.dispose();
    super.dispose();
  }

  void _calc() {
    final c = context.read<PrayerController>();
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if (lat == null || lng == null || !GeoMath.isValidCoordinate(lat, lng)) {
      setState(() {
        _error = context.tr('إحداثيات غير صالحة', 'Invalid coordinates');
        _result = null;
      });
      return;
    }
    final tz = TimeZones.tryLocation(_tz.text.trim()) != null
        ? _tz.text.trim()
        : 'UTC';
    setState(() {
      _error = null;
      _result = c.engine.compute(
        GeoLocation(name: 'calc', latitude: lat, longitude: lng, timezone: tz),
        c.settings,
        _date.year,
        _date.month,
        _date.day,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final h24 = context.watch<SettingsController>().use24h;
    final r = _result;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('حاسبة المواقيت', 'Prayer-time calculator')),
      ),
      body: PageList(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _lat,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr('خط العرض', 'Latitude'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _lng,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr('خط الطول', 'Longitude'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _tz,
            decoration: InputDecoration(
              labelText: context.tr(
                'المنطقة الزمنية (IANA)',
                'Time zone (IANA)',
              ),
              hintText: 'Asia/Riyadh',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today),
            label: Text('${_date.year}-${two(_date.month)}-${two(_date.day)}'),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (d != null) setState(() => _date = d);
            },
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _calc,
            child: Text(context.tr('احسب', 'Calculate')),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: NoticeBanner(_error!, kind: NoticeKind.warning),
            ),
          if (r != null) ...[
            SectionHeader(r.methodLabel),
            for (final p in PrayerName.values)
              ListTile(
                dense: true,
                leading: Icon(p.icon),
                title: Text(context.tr(p.ar, p.en)),
                trailing: Text(
                  formatClock(r.localAt(p)!, h24: h24),
                  style: context.text.titleMedium,
                ),
              ),
            for (final w in r.warnings)
              NoticeBanner(w, kind: NoticeKind.warning),
          ],
        ],
      ),
    );
  }
}
