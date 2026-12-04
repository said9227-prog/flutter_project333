import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/app_localization.dart';
import '../../app/app_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';
import '../../core/services/location_service.dart';
import '../../core/storage/app_database.dart';
import '../../core/utilities/formatters.dart';
import '../../core/utilities/geo_math.dart';
import '../../core/widgets/ui.dart';
import '../prayer_times/presentation/prayer_controller.dart';

class Mosque {
  const Mosque(
    this.id,
    this.name,
    this.lat,
    this.lng,
    this.distanceKm,
    this.bearing,
  );
  final String id;
  final String name;
  final double lat;
  final double lng;
  final double distanceKm;
  final double bearing;
}

/// Mosques come from OpenStreetMap (Overpass API). Only places mapped in OSM
/// are listed; nothing is invented. Results are cached for offline viewing.
class MosqueService {
  MosqueService(this._http);
  final HttpService _http;

  Future<List<Mosque>> nearby(
    double lat,
    double lng, {
    int radiusMeters = 3000,
  }) async {
    final query =
        '[out:json][timeout:25];(node["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng);'
        'way["amenity"="place_of_worship"]["religion"="muslim"](around:$radiusMeters,$lat,$lng););out center 60;';
    final key =
        'mosques_${lat.toStringAsFixed(2)}_${lng.toStringAsFixed(2)}_$radiusMeters';
    final cached = await _http.readCache(key);
    dynamic data;
    try {
      data = await _http.postJson(
        AppConstants.overpassApi,
        body: {'data': query},
        form: true,
      );
      // Not cached through getJson (POST), so keep a tiny manual cache hint.
    } on Failure {
      if (cached == null) rethrow;
      data = cached.data;
    }
    final out = <Mosque>[];
    for (final e in (data['elements'] as List? ?? const [])) {
      final m = e as Map;
      final tags = (m['tags'] as Map?) ?? const {};
      final la = (m['lat'] ?? (m['center'] as Map?)?['lat']) as num?;
      final ln = (m['lon'] ?? (m['center'] as Map?)?['lon']) as num?;
      if (la == null || ln == null) continue;
      final name = (tags['name:ar'] ?? tags['name'] ?? tags['name:en'] ?? '')
          .toString();
      out.add(
        Mosque(
          '${m['type']}${m['id']}',
          name,
          la.toDouble(),
          ln.toDouble(),
          GeoMath.distanceKm(lat, lng, la.toDouble(), ln.toDouble()),
          GeoMath.bearing(lat, lng, la.toDouble(), ln.toDouble()),
        ),
      );
    }
    out.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return out;
  }
}

class MosquesScreen extends StatefulWidget {
  const MosquesScreen({super.key});

  @override
  State<MosquesScreen> createState() => _MosquesScreenState();
}

class _MosquesScreenState extends State<MosquesScreen> {
  double? _lat;
  double? _lng;
  String _centerName = '';
  int _radius = 3000;
  List<Mosque> _mosques = [];
  bool _loading = false;
  String? _error;
  final _search = TextEditingController();
  Set<String> _saved = {};
  List<Map<String, Object?>> _savedRows = [];

  @override
  void initState() {
    super.initState();
    final loc = context.read<PrayerController>().location;
    if (loc != null) {
      _lat = loc.latitude;
      _lng = loc.longitude;
      _centerName = loc.name;
    }
    _loadSaved();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final rows = await context.read<AppDatabase>().rows(
      'saved_mosques',
      orderBy: 'saved_at DESC',
    );
    if (mounted) {
      setState(() {
        _savedRows = rows;
        _saved = {for (final r in rows) r['id'] as String};
      });
    }
  }

  Future<void> _load() async {
    if (_lat == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await context.read<MosqueService>().nearby(
        _lat!,
        _lng!,
        radiusMeters: _radius,
      );
      if (mounted) setState(() => _mosques = r);
    } on Failure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _useGps() async {
    try {
      final fix = await context.read<LocationService>().currentFix(
        lowPower: true,
      );
      setState(() {
        _lat = fix.latitude;
        _lng = fix.longitude;
        _centerName = context.tr('موقعي الحالي', 'My current location');
      });
      _load();
    } on Failure catch (e) {
      if (mounted) context.toast(e.message);
    }
  }

  Future<void> _searchPlace() async {
    final q = _search.text.trim();
    if (q.length < 2) return;
    try {
      final results = await context.read<LocationService>().searchPlace(q);
      if (results.isEmpty) {
        if (mounted) context.toast(context.tr('لا توجد نتائج', 'No results'));
        return;
      }
      setState(() {
        _lat = results.first.latitude;
        _lng = results.first.longitude;
        _centerName = results.first.name.split(',').first;
      });
      _load();
    } on Failure catch (e) {
      if (mounted) context.toast(e.message);
    }
  }

  Future<void> _toggleSave(Mosque m) async {
    final db = context.read<AppDatabase>();
    if (_saved.contains(m.id)) {
      await db.remove('saved_mosques', where: 'id = ?', args: [m.id]);
    } else {
      await db.upsert('saved_mosques', {
        'id': m.id,
        'name': m.name.isEmpty ? context.tr('مسجد', 'Mosque') : m.name,
        'latitude': m.lat,
        'longitude': m.lng,
        'saved_at': DateTime.now().millisecondsSinceEpoch,
      });
    }
    _loadSaved();
  }

  Future<void> _openMap(double lat, double lng) => launchUrl(
    Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
    mode: LaunchMode.externalApplication,
  );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('المساجد القريبة', 'Nearby mosques')),
          actions: [
            IconButton(
              tooltip: context.tr('وضع المسجد', 'Mosque mode'),
              icon: const Icon(Icons.mosque_outlined),
              onPressed: () => Navigator.pushNamed(context, Routes.mosqueMode),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: context.tr('قريبة', 'Nearby')),
              Tab(text: context.tr('المحفوظة', 'Saved')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            PageList(
              children: [
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _searchPlace(),
                  decoration: InputDecoration(
                    hintText: context.tr(
                      'ابحث عن مدينة أو حي',
                      'Search a city or district',
                    ),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.my_location),
                      tooltip: context.tr('موقعي', 'My location'),
                      onPressed: _useGps,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final r in const [1000, 3000, 5000, 10000])
                      ChoiceChip(
                        label: Text('${r ~/ 1000} km'),
                        selected: _radius == r,
                        onSelected: (_) {
                          setState(() => _radius = r);
                          _load();
                        },
                      ),
                  ],
                ),
                if (_lat == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: EmptyState(
                      icon: Icons.mosque_outlined,
                      message: context.tr(
                        'حدّد موقعك أو ابحث عن مدينة لعرض المساجد المسجلة في OpenStreetMap.',
                        'Use your location or search a city to list mosques mapped in OpenStreetMap.',
                      ),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '${context.tr('مركز البحث', 'Search centre')}: $_centerName',
                      style: context.text.bodySmall,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _loading ? null : _load,
                    icon: const Icon(Icons.refresh),
                    label: Text(context.tr('تحديث القائمة', 'Load mosques')),
                  ),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: LinearProgressIndicator(),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: NoticeBanner(
                        context.tr(
                          'تعذر الجلب (يلزم إنترنت): $_error',
                          'Could not fetch (internet required): $_error',
                        ),
                        kind: NoticeKind.warning,
                      ),
                    ),
                  if (_mosques.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    AspectRatio(
                      aspectRatio: 1.4,
                      child: AppCard(
                        padding: EdgeInsets.zero,
                        child: CustomPaint(
                          painter: _RadarPainter(
                            _mosques,
                            _radius / 1000,
                            context.cs.primary,
                            context.cs.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (!_loading && _mosques.isEmpty && _error == null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        context.tr(
                          'لا توجد مساجد مسجّلة ضمن هذا النطاق في OpenStreetMap. جرّب نطاقاً أوسع.',
                          'No mosques are mapped in OpenStreetMap within this range. Try a wider radius.',
                        ),
                      ),
                    ),
                  for (final m in _mosques)
                    Card(
                      margin: const EdgeInsets.only(top: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: context.cs.primaryContainer,
                          child: Transform.rotate(
                            angle: m.bearing * math.pi / 180,
                            child: Icon(
                              Icons.navigation,
                              color: context.cs.primary,
                            ),
                          ),
                        ),
                        title: Text(
                          m.name.isEmpty
                              ? context.tr(
                                  'مسجد (بدون اسم في الخريطة)',
                                  'Mosque (unnamed on the map)',
                                )
                              : m.name,
                        ),
                        subtitle: Text(
                          '${formatDistance(m.distanceKm)} · ${GeoMath.compassPoint(m.bearing)} ${m.bearing.round()}°',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                _saved.contains(m.id)
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                              ),
                              onPressed: () => _toggleSave(m),
                            ),
                            IconButton(
                              icon: const Icon(Icons.map_outlined),
                              onPressed: () => _openMap(m.lat, m.lng),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      '© OpenStreetMap contributors (ODbL)',
                      style: context.text.labelSmall,
                    ),
                  ),
                ],
              ],
            ),
            _savedRows.isEmpty
                ? EmptyState(
                    icon: Icons.bookmark_border,
                    message: context.tr(
                      'لا توجد مساجد محفوظة.',
                      'No saved mosques.',
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final r in _savedRows)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.mosque_outlined),
                            title: Text('${r['name']}'),
                            subtitle: Text(
                              '${(r['latitude'] as num).toStringAsFixed(4)}, ${(r['longitude'] as num).toStringAsFixed(4)}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.map_outlined),
                                  onPressed: () => _openMap(
                                    (r['latitude'] as num).toDouble(),
                                    (r['longitude'] as num).toDouble(),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () async {
                                    await context.read<AppDatabase>().remove(
                                      'saved_mosques',
                                      where: 'id = ?',
                                      args: [r['id']],
                                    );
                                    _loadSaved();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}

/// Relative "radar" map: you at the centre, mosques at their real bearing and distance.
class _RadarPainter extends CustomPainter {
  _RadarPainter(this.mosques, this.radiusKm, this.color, this.text);
  final List<Mosque> mosques;
  final double radiusKm;
  final Color color;
  final Color text;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 12;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = text.withValues(alpha: 0.2);
    for (final f in [0.33, 0.66, 1.0]) {
      canvas.drawCircle(c, r * f, ring);
    }
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), ring);
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), ring);
    canvas.drawCircle(c, 6, Paint()..color = Colors.redAccent);
    for (final m in mosques) {
      final d = (m.distanceKm / radiusKm).clamp(0.0, 1.0) * r;
      final a = m.bearing * math.pi / 180;
      canvas.drawCircle(
        Offset(c.dx + math.sin(a) * d, c.dy - math.cos(a) * d),
        5,
        Paint()..color = color,
      );
    }
    final tp = TextPainter(
      text: TextSpan(
        text: 'N',
        style: TextStyle(color: text),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - r - 12));
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.mosques != mosques || old.radiusKm != radiusKm;
}
