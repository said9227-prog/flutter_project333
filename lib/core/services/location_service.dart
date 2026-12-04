import 'dart:convert';

import 'package:geolocator/geolocator.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';
import '../network/http_service.dart';

/// A position fix, independent from the geolocator types.
class GeoFix {
  const GeoFix(this.latitude, this.longitude, {this.altitude, this.accuracy});
  final double latitude;
  final double longitude;
  final double? altitude;
  final double? accuracy;
}

/// A geocoding result from OpenStreetMap Nominatim.
class PlaceResult {
  const PlaceResult(this.name, this.latitude, this.longitude);
  final String name;
  final double latitude;
  final double longitude;
}

/// Location is requested on demand only (one-shot fixes, never continuous GPS)
/// and manual entry is always available as an alternative.
class LocationService {
  LocationService(this._http);
  final HttpService _http;

  Future<GeoFix> currentFix({bool lowPower = false}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const PermissionFailure('Location services are turned off.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const PermissionFailure('Location permission was not granted.');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: lowPower ? LocationAccuracy.low : LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 20),
      ),
    );
    return GeoFix(
      pos.latitude,
      pos.longitude,
      altitude: pos.altitude,
      accuracy: pos.accuracy,
    );
  }

  /// Last known fix without waking the GPS (used for travel detection).
  Future<GeoFix?> lastKnown() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final pos = await Geolocator.getLastKnownPosition();
      if (pos == null) return null;
      return GeoFix(pos.latitude, pos.longitude, altitude: pos.altitude);
    } catch (_) {
      return null;
    }
  }

  /// Searches a place name (city, district, address) through Nominatim.
  Future<List<PlaceResult>> searchPlace(String query) async {
    final url =
        '${AppConstants.nominatimSearch}?q=${Uri.encodeQueryComponent(query)}'
        '&format=json&limit=6&accept-language=ar,en';
    final result = await _http.getJson(url);
    final data = result.data;
    if (data is! List) return const [];
    return [
      for (final item in data)
        if (item is Map)
          PlaceResult(
            (item['display_name'] ?? '').toString(),
            double.tryParse('${item['lat']}') ?? 0,
            double.tryParse('${item['lon']}') ?? 0,
          ),
    ];
  }

  static String encode(GeoFix f) =>
      jsonEncode({'lat': f.latitude, 'lng': f.longitude});
}
