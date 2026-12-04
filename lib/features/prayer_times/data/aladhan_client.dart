import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/network/http_service.dart';
import '../../../core/utilities/timezones.dart';
import '../domain/prayer_models.dart';

/// Online reference timings from the AlAdhan Prayer Times API
/// (https://aladhan.com/prayer-times-api). Used only for validation and
/// comparison; the local engine stays authoritative.
class OnlinePrayerTimes {
  const OnlinePrayerTimes({
    required this.times,
    required this.timezone,
    required this.methodName,
    this.fromCache = false,
  });

  final Map<PrayerName, DateTime> times;
  final String? timezone;
  final String? methodName;
  final bool fromCache;
}

class AladhanClient {
  AladhanClient(this._http);
  final HttpService _http;

  /// adhan_dart method name -> AlAdhan method id. Methods without an AlAdhan
  /// equivalent are compared through a custom-angle request instead.
  static const Map<String, int> methodIds = {
    'jafari': 0,
    'karachi': 1,
    'northAmerica': 2,
    'muslimWorldLeague': 3,
    'ummAlQura': 4,
    'egyptian': 5,
    'tehran': 7,
    'gulfRegion': 8,
    'kuwait': 9,
    'qatar': 10,
    'singapore': 11,
    'france': 12,
    'turkiye': 13,
    'russia': 14,
    'moonsightingCommittee': 15,
    'dubai': 16,
    'tunisia': 18,
    'algerian': 19,
    'indonesian': 20,
    'morocco': 21,
    'portugal': 22,
    'jordan': 23,
  };

  /// Asks AlAdhan which IANA time zone contains a coordinate (needs internet;
  /// users can always choose the zone manually instead).
  Future<String?> timezoneFor(double lat, double lng) async {
    final n = DateTime.now();
    final date =
        '${n.day.toString().padLeft(2, '0')}-${n.month.toString().padLeft(2, '0')}-${n.year}';
    final result = await _http.getJson(
      '${AppConstants.aladhanBase}/timings/$date?latitude=$lat&longitude=$lng&method=3',
    );
    final data = result.data;
    if (data is Map && data['data'] is Map) {
      final meta = (data['data'] as Map)['meta'];
      if (meta is Map) return meta['timezone']?.toString();
    }
    return null;
  }

  String buildUrl(
    GeoLocation loc,
    PrayerSettings s,
    int y,
    int m,
    int d, {
    required double fajrAngle,
    required double ishaAngle,
  }) {
    final date =
        '${d.toString().padLeft(2, '0')}-${m.toString().padLeft(2, '0')}-$y';
    final id = methodIds[s.method];
    final lat = switch (s.highLatitude) {
      'middle' => 1,
      'seventh' => 2,
      'angle' => 3,
      _ => loc.latitude.abs() > 48 ? 2 : 1,
    };
    final tune = [
      0,
      s.adjustmentFor(PrayerName.fajr),
      s.adjustmentFor(PrayerName.sunrise),
      s.adjustmentFor(PrayerName.dhuhr),
      s.adjustmentFor(PrayerName.asr),
      s.adjustmentFor(PrayerName.maghrib),
      0,
      s.adjustmentFor(PrayerName.isha),
      0,
    ].join(',');
    final methodPart = (id == null || s.hasCustomAngles)
        ? 'method=99&methodSettings=$fajrAngle,null,$ishaAngle'
        : 'method=$id';
    return '${AppConstants.aladhanBase}/timings/$date'
        '?latitude=${loc.latitude}&longitude=${loc.longitude}'
        '&$methodPart&school=${s.madhab == 'hanafi' ? 1 : 0}'
        '&latitudeAdjustmentMethod=$lat&tune=$tune';
  }

  Future<OnlinePrayerTimes> fetch(
    GeoLocation loc,
    PrayerSettings s,
    int y,
    int m,
    int d, {
    required double fajrAngle,
    required double ishaAngle,
  }) async {
    final url = buildUrl(
      loc,
      s,
      y,
      m,
      d,
      fajrAngle: fajrAngle,
      ishaAngle: ishaAngle,
    );
    final result = await _http.getJson(
      url,
      cacheKey: 'aladhan_${loc.cacheKey}_${s.method}_${s.madhab}_${y}_${m}_$d',
    );
    final data = result.data;
    if (data is! Map || data['data'] is! Map) {
      throw const NetworkFailure('Unexpected AlAdhan response.');
    }
    final payload = data['data'] as Map;
    final timings = payload['timings'];
    if (timings is! Map) {
      throw const NetworkFailure('AlAdhan response has no timings.');
    }
    final meta = payload['meta'] is Map ? payload['meta'] as Map : const {};
    final tzName = meta['timezone']?.toString();
    final zone = TimeZones.tryLocation(tzName) != null ? tzName! : loc.timezone;
    final names = {
      PrayerName.fajr: 'Fajr',
      PrayerName.sunrise: 'Sunrise',
      PrayerName.dhuhr: 'Dhuhr',
      PrayerName.asr: 'Asr',
      PrayerName.maghrib: 'Maghrib',
      PrayerName.isha: 'Isha',
    };
    final out = <PrayerName, DateTime>{};
    for (final e in names.entries) {
      final raw = timings[e.value]?.toString() ?? '';
      final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(raw);
      if (match == null) continue;
      out[e.key] = TimeZones.wall(
        zone,
        y,
        m,
        d,
        int.parse(match.group(1)!),
        int.parse(match.group(2)!),
      ).toUtc();
    }
    if (out.length < 6) {
      throw const NetworkFailure('Incomplete AlAdhan timings.');
    }
    final methodMeta = meta['method'];
    return OnlinePrayerTimes(
      times: out,
      timezone: tzName,
      methodName: methodMeta is Map ? methodMeta['name']?.toString() : null,
      fromCache: result.fromCache,
    );
  }
}
