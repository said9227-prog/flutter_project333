import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/app_localization.dart';
import '../../../core/errors/failures.dart';
import '../../../core/services/location_service.dart';
import '../../../core/utilities/geo_math.dart';
import '../../../core/utilities/timezones.dart';
import '../../../core/widgets/ui.dart';
import '../data/aladhan_client.dart';
import '../domain/prayer_models.dart';
import 'prayer_controller.dart';

/// GPS, city search, manual coordinates and saved locations.
class LocationsScreen extends StatefulWidget {
  const LocationsScreen({super.key});

  @override
  State<LocationsScreen> createState() => _LocationsScreenState();
}

class _LocationsScreenState extends State<LocationsScreen> {
  final _search = TextEditingController();
  final _name = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _elev = TextEditingController();
  String _tz = 'UTC';
  List<PlaceResult> _results = [];
  bool _searching = false;

  @override
  void initState() {
    super.initState();
    final c = context.read<PrayerController>();
    _tz = c.location?.timezone ?? TimeZones.location(null).name;
  }

  @override
  void dispose() {
    _search.dispose();
    _name.dispose();
    _lat.dispose();
    _lng.dispose();
    _elev.dispose();
    super.dispose();
  }

  Future<void> _gps() async {
    final ok = await confirm(
      context,
      context.tr(
        'يحتاج العوني إلى موقعك مرة واحدة فقط لحساب مواقيت الصلاة والقبلة. لا يُرسل موقعك إلى أي خادم تابع للتطبيق، ولا يُستخدم GPS بشكل مستمر.',
        'ALOUNI needs your position once to calculate prayer times and Qibla. Your position is not sent to any ALOUNI server and GPS is never used continuously.',
      ),
      title: context.tr('لماذا الموقع؟', 'Why location?'),
    );
    if (!ok || !mounted) return;
    final c = context.read<PrayerController>();
    await c.useGps();
    if (!mounted) return;
    if (c.error != null) {
      context.toast(c.error!);
    } else {
      context.toast(
        context.tr(
          'تم تحديث الموقع وإعادة جدولة التنبيهات.',
          'Location updated and alerts rescheduled.',
        ),
      );
    }
  }

  Future<void> _doSearch() async {
    final q = _search.text.trim();
    if (q.length < 2) return;
    setState(() => _searching = true);
    try {
      final r = await context.read<LocationService>().searchPlace(q);
      if (mounted) setState(() => _results = r);
    } on Failure catch (e) {
      if (mounted) {
        context.toast(
          context.tr(
            'البحث يحتاج إنترنت: ${e.message}',
            'Search needs internet: ${e.message}',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _fill(PlaceResult p) {
    _name.text = p.name.split(',').take(2).join(',').trim();
    _lat.text = p.latitude.toStringAsFixed(5);
    _lng.text = p.longitude.toStringAsFixed(5);
    setState(() {});
  }

  Future<void> _detectTz() async {
    final lat = double.tryParse(_lat.text);
    final lng = double.tryParse(_lng.text);
    if (lat == null || lng == null) return;
    try {
      final z = await context.read<AladhanClient>().timezoneFor(lat, lng);
      if (z != null && TimeZones.tryLocation(z) != null && mounted) {
        setState(() => _tz = z);
      }
    } on Failure {
      if (mounted) {
        context.toast(
          context.tr(
            'تعذر الكشف عبر الإنترنت، اختر المنطقة يدوياً.',
            'Could not detect online; pick the zone manually.',
          ),
        );
      }
    }
  }

  Future<void> _pickTz() async {
    final names = TimeZones.allNames();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _TzPicker(names: names),
    );
    if (picked != null) setState(() => _tz = picked);
  }

  Future<void> _apply({required bool save}) async {
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if (lat == null || lng == null || !GeoMath.isValidCoordinate(lat, lng)) {
      context.toast(
        context.tr(
          'إحداثيات غير صالحة: العرض -90..90 والطول -180..180',
          'Invalid coordinates: latitude -90..90, longitude -180..180',
        ),
      );
      return;
    }
    final c = context.read<PrayerController>();
    final name = _name.text.trim().isEmpty
        ? '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}'
        : _name.text.trim();
    await c.setLocation(
      GeoLocation(
        name: name,
        latitude: lat,
        longitude: lng,
        elevation: double.tryParse(_elev.text.trim()),
        timezone: _tz,
      ),
    );
    if (save) await c.saveCurrentLocation();
    if (mounted) {
      context.toast(context.tr('تم حفظ الموقع.', 'Location applied.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('الموقع', 'Location'))),
      body: PageList(
        children: [
          if (c.location != null)
            AppCard(
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: context.cs.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.location!.name, style: context.text.titleMedium),
                        Text(
                          '${c.location!.latitude.toStringAsFixed(4)}, ${c.location!.longitude.toStringAsFixed(4)} · ${c.location!.timezone}',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('حفظ', 'Save'),
                    icon: const Icon(Icons.bookmark_add_outlined),
                    onPressed: c.saveCurrentLocation,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: c.busy ? null : _gps,
            icon: c.busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              context.tr(
                'استخدام موقعي الحالي (GPS)',
                'Use my current location (GPS)',
              ),
            ),
          ),
          SectionHeader(context.tr('البحث عن مدينة', 'Search a place')),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _doSearch(),
            decoration: InputDecoration(
              hintText: context.tr(
                'مدينة، حي، عنوان ...',
                'City, district, address ...',
              ),
              suffixIcon: IconButton(
                icon: _searching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search),
                onPressed: _doSearch,
              ),
            ),
          ),
          for (final r in _results)
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: Text(r.name, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${r.latitude.toStringAsFixed(4)}, ${r.longitude.toStringAsFixed(4)}',
              ),
              onTap: () => _fill(r),
            ),
          SectionHeader(context.tr('إدخال يدوي', 'Manual entry')),
          AppCard(
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: context.tr('الاسم', 'Name'),
                  ),
                ),
                const SizedBox(height: 8),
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
                  controller: _elev,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'الارتفاع بالمتر (اختياري)',
                      'Elevation in metres (optional)',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule),
                  title: Text(_tz),
                  subtitle: Text(
                    '${TimeZones.offsetLabel(_tz)} · ${context.tr('تحتسب التوقيت الصيفي تلقائياً', 'daylight saving handled automatically')}',
                  ),
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      IconButton(
                        tooltip: context.tr(
                          'كشف عبر الإنترنت',
                          'Detect online',
                        ),
                        icon: const Icon(Icons.travel_explore),
                        onPressed: _detectTz,
                      ),
                      IconButton(
                        tooltip: context.tr('اختيار', 'Choose'),
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: _pickTz,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _apply(save: false),
                        child: Text(context.tr('تطبيق', 'Apply')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _apply(save: true),
                        child: Text(context.tr('تطبيق وحفظ', 'Apply & save')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('المواقع المحفوظة', 'Saved locations')),
          if (c.saved.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                context.tr('لا توجد مواقع محفوظة.', 'No saved locations yet.'),
              ),
            ),
          for (final l in c.saved)
            Dismissible(
              key: ValueKey('loc${l.id}'),
              direction: DismissDirection.endToStart,
              background: Container(
                color: context.cs.errorContainer,
                alignment: AlignmentDirectional.centerEnd,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: const Icon(Icons.delete_outline),
              ),
              onDismissed: (_) => c.deleteSaved(l.id!),
              child: ListTile(
                leading: const Icon(Icons.place_outlined),
                title: Text(l.name),
                subtitle: Text(
                  '${l.latitude.toStringAsFixed(3)}, ${l.longitude.toStringAsFixed(3)} · ${l.timezone}',
                ),
                onTap: () => c.setLocation(l),
              ),
            ),
        ],
      ),
    );
  }
}

class _TzPicker extends StatefulWidget {
  const _TzPicker({required this.names});
  final List<String> names;

  @override
  State<_TzPicker> createState() => _TzPickerState();
}

class _TzPickerState extends State<_TzPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.names
        .where((n) => n.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: context.tr(
                  'ابحث (مثال: Asia/Riyadh)',
                  'Search (e.g. Asia/Riyadh)',
                ),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (_, i) => ListTile(
                dense: true,
                title: Text(filtered[i]),
                trailing: Text(TimeZones.offsetLabel(filtered[i])),
                onTap: () => Navigator.pop(context, filtered[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
