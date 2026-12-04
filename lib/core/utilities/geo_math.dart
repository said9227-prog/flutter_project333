import 'dart:math' as math;

/// Great-circle helpers (no network, no sensors).
class GeoMath {
  GeoMath._();

  static const double earthRadiusKm = 6371.0088;

  static double _rad(double d) => d * math.pi / 180;
  static double _deg(double r) => r * 180 / math.pi;

  static bool isValidCoordinate(double lat, double lng) =>
      lat.isFinite &&
      lng.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;

  /// Haversine distance in kilometres.
  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    return 2 * earthRadiusKm * math.asin(math.min(1, math.sqrt(a)));
  }

  /// Initial bearing (0..360, clockwise from true north).
  static double bearing(double lat1, double lng1, double lat2, double lng2) {
    final dLng = _rad(lng2 - lng1);
    final y = math.sin(dLng) * math.cos(_rad(lat2));
    final x =
        math.cos(_rad(lat1)) * math.sin(_rad(lat2)) -
        math.sin(_rad(lat1)) * math.cos(_rad(lat2)) * math.cos(dLng);
    return normalizeDegrees(_deg(math.atan2(y, x)));
  }

  static double normalizeDegrees(double d) => ((d % 360) + 360) % 360;

  /// Smallest signed angle from [from] to [to] in (-180, 180].
  static double angleDelta(double from, double to) {
    var d = normalizeDegrees(to - from);
    if (d > 180) d -= 360;
    return d;
  }

  static String compassPoint(double degrees) {
    const names = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    return names[((normalizeDegrees(degrees) + 22.5) ~/ 45) % 8];
  }
}
