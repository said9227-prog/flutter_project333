import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:material_ui/material_ui.dart';

import '../../../core/utilities/timezones.dart';

/// The prayers and sun events shown by the app.
enum PrayerName {
  fajr('الفجر', 'Fajr', Icons.nights_stay_outlined),
  sunrise('الشروق', 'Sunrise', Icons.wb_twilight),
  dhuhr('الظهر', 'Dhuhr', Icons.wb_sunny_outlined),
  asr('العصر', 'Asr', Icons.sunny_snowing),
  maghrib('المغرب', 'Maghrib', Icons.wb_twilight),
  isha('العشاء', 'Isha', Icons.dark_mode_outlined);

  const PrayerName(this.ar, this.en, this.icon);
  final String ar;
  final String en;
  final IconData icon;

  /// Sunrise is a time marker, not an obligatory prayer.
  bool get isPrayer => this != PrayerName.sunrise;

  adhan.Prayer get engineKey => switch (this) {
    PrayerName.fajr => adhan.Prayer.fajr,
    PrayerName.sunrise => adhan.Prayer.sunrise,
    PrayerName.dhuhr => adhan.Prayer.dhuhr,
    PrayerName.asr => adhan.Prayer.asr,
    PrayerName.maghrib => adhan.Prayer.maghrib,
    PrayerName.isha => adhan.Prayer.isha,
  };

  static const List<PrayerName> obligatory = [fajr, dhuhr, asr, maghrib, isha];
}

/// A geographic location with its IANA time zone. Valid anywhere on Earth.
class GeoLocation {
  const GeoLocation({
    this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.elevation,
    required this.timezone,
    this.isGps = false,
  });

  final int? id;
  final String name;
  final double latitude;
  final double longitude;
  final double? elevation;
  final String timezone;
  final bool isGps;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': latitude,
    'lng': longitude,
    'elevation': elevation,
    'tz': timezone,
    'gps': isGps,
  };

  factory GeoLocation.fromJson(Map<String, dynamic> j) => GeoLocation(
    id: j['id'] as int?,
    name: (j['name'] ?? '') as String,
    latitude: (j['lat'] as num).toDouble(),
    longitude: (j['lng'] as num).toDouble(),
    elevation: (j['elevation'] as num?)?.toDouble(),
    timezone: (j['tz'] ?? 'UTC') as String,
    isGps: (j['gps'] ?? false) as bool,
  );

  GeoLocation copyWith({
    int? id,
    String? name,
    String? timezone,
    bool? isGps,
    double? elevation,
  }) => GeoLocation(
    id: id ?? this.id,
    name: name ?? this.name,
    latitude: latitude,
    longitude: longitude,
    elevation: elevation ?? this.elevation,
    timezone: timezone ?? this.timezone,
    isGps: isGps ?? this.isGps,
  );

  String get cacheKey =>
      '${latitude.toStringAsFixed(3)}_${longitude.toStringAsFixed(3)}';
}

/// User's prayer calculation configuration. The selected method is never
/// changed automatically.
class PrayerSettings {
  const PrayerSettings({
    this.method = 'muslimWorldLeague',
    this.madhab = 'shafi',
    this.highLatitude = 'auto',
    this.polar = 'unresolved',
    this.customFajrAngle,
    this.customIshaAngle,
    this.adjustments = const {},
  });

  /// Name of an adhan.CalculationMethod value.
  final String method;

  /// 'shafi' (standard Asr: shadow = 1x) or 'hanafi' (shadow = 2x).
  final String madhab;

  /// 'auto' | 'middle' | 'seventh' | 'angle'
  final String highLatitude;

  /// 'unresolved' | 'aqrabBalad' | 'aqrabYaum'
  final String polar;
  final double? customFajrAngle;
  final double? customIshaAngle;

  /// Manual minute adjustments keyed by PrayerName.name.
  final Map<String, int> adjustments;

  bool get hasCustomAngles =>
      customFajrAngle != null || customIshaAngle != null;

  int adjustmentFor(PrayerName p) => adjustments[p.name] ?? 0;

  PrayerSettings copyWith({
    String? method,
    String? madhab,
    String? highLatitude,
    String? polar,
    double? customFajrAngle,
    double? customIshaAngle,
    bool clearCustomAngles = false,
    Map<String, int>? adjustments,
  }) => PrayerSettings(
    method: method ?? this.method,
    madhab: madhab ?? this.madhab,
    highLatitude: highLatitude ?? this.highLatitude,
    polar: polar ?? this.polar,
    customFajrAngle: clearCustomAngles
        ? null
        : (customFajrAngle ?? this.customFajrAngle),
    customIshaAngle: clearCustomAngles
        ? null
        : (customIshaAngle ?? this.customIshaAngle),
    adjustments: adjustments ?? this.adjustments,
  );

  Map<String, dynamic> toJson() => {
    'method': method,
    'madhab': madhab,
    'highLat': highLatitude,
    'polar': polar,
    'fajrAngle': customFajrAngle,
    'ishaAngle': customIshaAngle,
    'adjust': adjustments,
  };

  factory PrayerSettings.fromJson(Map<String, dynamic> j) => PrayerSettings(
    method: (j['method'] ?? 'muslimWorldLeague') as String,
    madhab: (j['madhab'] ?? 'shafi') as String,
    highLatitude: (j['highLat'] ?? 'auto') as String,
    polar: (j['polar'] ?? 'unresolved') as String,
    customFajrAngle: (j['fajrAngle'] as num?)?.toDouble(),
    customIshaAngle: (j['ishaAngle'] as num?)?.toDouble(),
    adjustments: {
      for (final e in ((j['adjust'] ?? {}) as Map).entries)
        e.key as String: (e.value as num).toInt(),
    },
  );
}

enum PrayerSource { local, online }

class NextPrayer {
  const NextPrayer(this.name, this.at);
  final PrayerName name;
  final DateTime at;
  Duration remaining(DateTime now) => at.difference(now);
}

/// Prayer times of one calendar day at one location. Stored as absolute
/// instants, rendered in the location's time zone.
class DailyPrayerTimes {
  const DailyPrayerTimes({
    required this.year,
    required this.month,
    required this.day,
    required this.times,
    required this.timezone,
    required this.methodLabel,
    this.source = PrayerSource.local,
    this.valid = true,
    this.warnings = const [],
    this.highLatitudeNote,
  });

  final int year;
  final int month;
  final int day;
  final Map<PrayerName, DateTime> times;
  final String timezone;
  final String methodLabel;
  final PrayerSource source;
  final bool valid;
  final List<String> warnings;
  final String? highLatitudeNote;

  DateTime? at(PrayerName p) => times[p];

  /// Wall-clock time in the location's zone.
  DateTime? localAt(PrayerName p) {
    final t = times[p];
    return t == null ? null : TimeZones.toZone(t, timezone);
  }

  /// Next obligatory prayer after [now] within this day, or null if all passed.
  NextPrayer? nextAfter(DateTime now) {
    for (final p in PrayerName.obligatory) {
      final t = times[p];
      if (t != null && t.isAfter(now)) return NextPrayer(p, t);
    }
    return null;
  }

  /// The prayer whose time most recently started (including sunrise).
  PrayerName? currentAt(DateTime now) {
    PrayerName? current;
    for (final p in PrayerName.values) {
      final t = times[p];
      if (t != null && !t.isAfter(now)) current = p;
    }
    return current;
  }
}
