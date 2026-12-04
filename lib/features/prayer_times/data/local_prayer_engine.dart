import 'package:adhan_dart/adhan_dart.dart' as adhan;

import '../../../core/errors/failures.dart';
import '../../../core/utilities/geo_math.dart';
import '../domain/prayer_models.dart';

/// Offline astronomical prayer-time calculation.
///
/// Engine selection: `adhan_dart` (maintained Dart port of the Adhan library,
/// MIT licensed, solar-position based, null-safe, supports 20+ regional
/// methods, high-latitude rules and polar-circle resolution). The legacy
/// `adhan` package is capped at Dart <3 and cannot be used on current SDKs.
///
/// Elevation is stored with a location but is intentionally *not* applied to
/// sunrise/sunset: most authorities publish sea-level timetables.
class LocalPrayerEngine {
  const LocalPrayerEngine();

  static const List<adhan.CalculationMethod> methods = [
    adhan.CalculationMethod.ummAlQura,
    adhan.CalculationMethod.muslimWorldLeague,
    adhan.CalculationMethod.egyptian,
    adhan.CalculationMethod.karachi,
    adhan.CalculationMethod.northAmerica,
    adhan.CalculationMethod.dubai,
    adhan.CalculationMethod.kuwait,
    adhan.CalculationMethod.qatar,
    adhan.CalculationMethod.gulfRegion,
    adhan.CalculationMethod.singapore,
    adhan.CalculationMethod.indonesian,
    adhan.CalculationMethod.turkiye,
    adhan.CalculationMethod.moonsightingCommittee,
    adhan.CalculationMethod.tehran,
    adhan.CalculationMethod.jafari,
    adhan.CalculationMethod.france,
    adhan.CalculationMethod.russia,
    adhan.CalculationMethod.jordan,
    adhan.CalculationMethod.morocco,
    adhan.CalculationMethod.algerian,
    adhan.CalculationMethod.tunisia,
    adhan.CalculationMethod.portugal,
    adhan.CalculationMethod.other,
  ];

  static adhan.CalculationMethod methodByName(String name) =>
      adhan.CalculationMethod.values.firstWhere(
        (m) => m.name == name,
        orElse: () => adhan.CalculationMethod.muslimWorldLeague,
      );

  static adhan.CalculationParameters baseParameters(
    adhan.CalculationMethod m,
  ) => switch (m) {
    adhan.CalculationMethod.algerian =>
      adhan.CalculationMethodParameters.algerian(),
    adhan.CalculationMethod.dubai => adhan.CalculationMethodParameters.dubai(),
    adhan.CalculationMethod.egyptian =>
      adhan.CalculationMethodParameters.egyptian(),
    adhan.CalculationMethod.france =>
      adhan.CalculationMethodParameters.france(),
    adhan.CalculationMethod.gulfRegion =>
      adhan.CalculationMethodParameters.gulfRegion(),
    adhan.CalculationMethod.indonesian =>
      adhan.CalculationMethodParameters.indonesian(),
    adhan.CalculationMethod.jafari =>
      adhan.CalculationMethodParameters.jafari(),
    adhan.CalculationMethod.jordan =>
      adhan.CalculationMethodParameters.jordan(),
    adhan.CalculationMethod.karachi =>
      adhan.CalculationMethodParameters.karachi(),
    adhan.CalculationMethod.kuwait =>
      adhan.CalculationMethodParameters.kuwait(),
    adhan.CalculationMethod.moonsightingCommittee =>
      adhan.CalculationMethodParameters.moonsightingCommittee(),
    adhan.CalculationMethod.morocco =>
      adhan.CalculationMethodParameters.morocco(),
    adhan.CalculationMethod.muslimWorldLeague =>
      adhan.CalculationMethodParameters.muslimWorldLeague(),
    adhan.CalculationMethod.northAmerica =>
      adhan.CalculationMethodParameters.northAmerica(),
    adhan.CalculationMethod.other => adhan.CalculationMethodParameters.other(),
    adhan.CalculationMethod.portugal =>
      adhan.CalculationMethodParameters.portugal(),
    adhan.CalculationMethod.qatar => adhan.CalculationMethodParameters.qatar(),
    adhan.CalculationMethod.russia =>
      adhan.CalculationMethodParameters.russia(),
    adhan.CalculationMethod.singapore =>
      adhan.CalculationMethodParameters.singapore(),
    adhan.CalculationMethod.tehran =>
      adhan.CalculationMethodParameters.tehran(),
    adhan.CalculationMethod.tunisia =>
      adhan.CalculationMethodParameters.tunisia(),
    adhan.CalculationMethod.turkiye =>
      adhan.CalculationMethodParameters.turkiye(),
    adhan.CalculationMethod.ummAlQura =>
      adhan.CalculationMethodParameters.ummAlQura(),
  };

  /// Resolves the effective high-latitude rule for a location.
  static adhan.HighLatitudeRule resolveHighLatitude(
    String setting,
    double lat,
  ) {
    switch (setting) {
      case 'middle':
        return adhan.HighLatitudeRule.middleOfTheNight;
      case 'seventh':
        return adhan.HighLatitudeRule.seventhOfTheNight;
      case 'angle':
        return adhan.HighLatitudeRule.twilightAngle;
      default:
        return lat.abs() > 48
            ? adhan.HighLatitudeRule.seventhOfTheNight
            : adhan.HighLatitudeRule.middleOfTheNight;
    }
  }

  adhan.CalculationParameters buildParameters(
    PrayerSettings s,
    double latitude,
  ) {
    final params = baseParameters(methodByName(s.method));
    if (s.customFajrAngle != null) params.fajrAngle = s.customFajrAngle!;
    if (s.customIshaAngle != null) {
      params.ishaAngle = s.customIshaAngle!;
      params.ishaInterval = 0;
    }
    params.madhab = s.madhab == 'hanafi'
        ? adhan.Madhab.hanafi
        : adhan.Madhab.shafi;
    params.highLatitudeRule = resolveHighLatitude(s.highLatitude, latitude);
    params.polarCircleResolution = switch (s.polar) {
      'aqrabBalad' => adhan.PolarCircleResolution.aqrabBalad,
      'aqrabYaum' => adhan.PolarCircleResolution.aqrabYaum,
      _ => adhan.PolarCircleResolution.unresolved,
    };
    for (final p in PrayerName.values) {
      params.adjustments[p.engineKey] = s.adjustmentFor(p);
    }
    return params;
  }

  String methodLabel(PrayerSettings s) {
    final base = methodByName(s.method).displayName;
    final angles = s.hasCustomAngles ? ' (custom angles)' : '';
    final asr = s.madhab == 'hanafi' ? 'Hanafi Asr' : 'Standard Asr';
    return '$base$angles - $asr';
  }

  /// Calculates the prayer times for the calendar day [y]-[m]-[d] at [loc].
  DailyPrayerTimes compute(
    GeoLocation loc,
    PrayerSettings s,
    int y,
    int m,
    int d,
  ) {
    if (!GeoMath.isValidCoordinate(loc.latitude, loc.longitude)) {
      throw InvalidCoordinatesFailure(
        'Invalid coordinates: ${loc.latitude}, ${loc.longitude}',
      );
    }
    final params = buildParameters(s, loc.latitude);
    final adhan.PrayerTimes pt;
    try {
      pt = adhan.PrayerTimes(
        date: DateTime.utc(y, m, d),
        coordinates: adhan.Coordinates(loc.latitude, loc.longitude),
        calculationParameters: params,
      );
    } catch (e) {
      throw CalculationFailure('Prayer calculation failed: $e');
    }

    final times = <PrayerName, DateTime>{
      PrayerName.fajr: pt.fajr.toUtc(),
      PrayerName.sunrise: pt.sunrise.toUtc(),
      PrayerName.dhuhr: pt.dhuhr.toUtc(),
      PrayerName.asr: pt.asr.toUtc(),
      PrayerName.maghrib: pt.maghrib.toUtc(),
      PrayerName.isha: pt.isha.toUtc(),
    };

    final warnings = <String>[];
    var valid = true;
    DateTime? previous;
    for (final p in PrayerName.values) {
      final t = times[p]!;
      if (previous != null && !t.isAfter(previous)) {
        valid = false;
        warnings.add(
          'Calculated order is invalid at ${p.en}; the sun does not follow normal twilight rules here.',
        );
        break;
      }
      previous = t;
    }
    final span = times[PrayerName.isha]!.difference(times[PrayerName.fajr]!);
    if (valid && (span.inHours > 24 || span.isNegative)) {
      valid = false;
      warnings.add('Day length is outside 24 hours; times were rejected.');
    }

    String? note;
    final lat = loc.latitude.abs();
    if (lat > 48) {
      final rule = resolveHighLatitude(s.highLatitude, loc.latitude);
      final ruleName = switch (rule) {
        adhan.HighLatitudeRule.middleOfTheNight => 'middle of the night',
        adhan.HighLatitudeRule.seventhOfTheNight => 'one-seventh of the night',
        adhan.HighLatitudeRule.twilightAngle =>
          'angle-based (twilight portion)',
      };
      note =
          'High-latitude rule: $ruleName '
          '(${s.highLatitude == 'auto' ? 'automatic for latitude above 48°' : 'chosen by you'}).';
      if (lat >= 65) {
        warnings.add(
          'Latitude ${loc.latitude.toStringAsFixed(1)}° is close to the polar circle: '
          'compare with your local mosque or authority.',
        );
      }
    }

    return DailyPrayerTimes(
      year: y,
      month: m,
      day: d,
      times: times,
      timezone: loc.timezone,
      methodLabel: methodLabel(s),
      valid: valid,
      warnings: warnings,
      highLatitudeNote: note,
    );
  }

  /// Qibla bearing from true north, in degrees.
  double qiblaBearing(double lat, double lng) =>
      adhan.Qibla.qibla(adhan.Coordinates(lat, lng));
}
