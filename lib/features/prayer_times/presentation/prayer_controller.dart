import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/failures.dart';
import '../../../core/services/location_service.dart';
import '../../../core/storage/app_database.dart';
import '../../../core/storage/prefs_store.dart';
import '../../../core/utilities/geo_math.dart';
import '../../../core/utilities/timezones.dart';
import '../../prayer_notifications/notification_engine.dart';
import '../../settings/settings_controller.dart';
import '../data/local_prayer_engine.dart';
import '../data/prayer_accuracy_system.dart';
import '../domain/prayer_models.dart';

/// Holds the active location, calculation settings and today's times.
/// All numbers come from the local engine; online checks are advisory.
class PrayerController extends ChangeNotifier {
  PrayerController({
    required PrefsStore prefs,
    required AppDatabase db,
    required LocalPrayerEngine engine,
    required PrayerAccuracySystem accuracy,
    required NotificationEngine notifications,
    required LocationService locationService,
    required SettingsController settings,
  }) : _prefs = prefs,
       _db = db,
       _engine = engine,
       _accuracy = accuracy,
       _notifications = notifications,
       _location = locationService,
       _settings = settings;

  final PrefsStore _prefs;
  final AppDatabase _db;
  final LocalPrayerEngine _engine;
  final PrayerAccuracySystem _accuracy;
  final NotificationEngine _notifications;
  final LocationService _location;
  final SettingsController _settings;

  PrayerSettings settings = const PrayerSettings();
  GeoLocation? location;
  DailyPrayerTimes? today;
  AccuracyReport? report;
  String? error;
  bool busy = false;
  String? travelMessage;
  List<GeoLocation> saved = [];

  LocalPrayerEngine get engine => _engine;
  PrayerAccuracySystem get accuracy => _accuracy;
  NotificationEngine get notifications => _notifications;

  bool get hasLocation => location != null;

  Future<void> init() async {
    final s = _prefs.getJson(PrefKeys.prayerSettings);
    if (s != null) settings = PrayerSettings.fromJson(s);
    final l = _prefs.getJson(PrefKeys.activeLocation);
    if (l != null) location = GeoLocation.fromJson(l);
    await loadSaved();
    _recomputeToday();
    notifyListeners();
    if (location != null) {
      // Re-plan on every launch so alarms always cover the next days.
      await reschedule();
    }
  }

  Future<void> loadSaved() async {
    final rows = await _db.rows('saved_locations', orderBy: 'created_at DESC');
    saved = [
      for (final r in rows)
        GeoLocation(
          id: r['id'] as int,
          name: r['name'] as String,
          latitude: (r['latitude'] as num).toDouble(),
          longitude: (r['longitude'] as num).toDouble(),
          elevation: (r['elevation'] as num?)?.toDouble(),
          timezone: r['timezone'] as String,
        ),
    ];
  }

  /// Sets the calculation location (GPS or manual) and recomputes everything.
  Future<void> setLocation(GeoLocation loc, {bool persist = true}) async {
    if (!GeoMath.isValidCoordinate(loc.latitude, loc.longitude)) {
      throw const InvalidCoordinatesFailure(
        'Latitude must be -90..90 and longitude -180..180.',
      );
    }
    location = loc;
    if (persist) await _prefs.setJson(PrefKeys.activeLocation, loc.toJson());
    _recomputeToday();
    notifyListeners();
    await reschedule();
    await runAccuracyCheck();
  }

  Future<void> saveCurrentLocation() async {
    final l = location;
    if (l == null) return;
    await _db.upsert('saved_locations', {
      'name': l.name,
      'latitude': l.latitude,
      'longitude': l.longitude,
      'elevation': l.elevation,
      'timezone': l.timezone,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await loadSaved();
    notifyListeners();
  }

  Future<void> deleteSaved(int id) async {
    await _db.remove('saved_locations', where: 'id = ?', args: [id]);
    await loadSaved();
    notifyListeners();
  }

  Future<void> updateSettings(PrayerSettings s) async {
    settings = s;
    await _prefs.setJson(PrefKeys.prayerSettings, s.toJson());
    _recomputeToday();
    notifyListeners();
    await reschedule();
    await runAccuracyCheck();
  }

  /// Gets a one-off GPS fix (user initiated), names it, and activates it.
  Future<void> useGps({String? name}) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      final fix = await _location.currentFix();
      var tzName = _prefs.getString(PrefKeys.lastDeviceTimezone) ?? 'UTC';
      try {
        tzName = (await FlutterTimezone.getLocalTimezone()).identifier;
      } catch (_) {}
      await setLocation(
        GeoLocation(
          name:
              name ??
              'GPS ${fix.latitude.toStringAsFixed(2)}, ${fix.longitude.toStringAsFixed(2)}',
          latitude: fix.latitude,
          longitude: fix.longitude,
          elevation: fix.altitude,
          timezone: tzName,
          isGps: true,
        ),
      );
    } on Failure catch (e) {
      error = e.message;
    } catch (e) {
      error = e.toString();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  DailyPrayerTimes? timesFor(DateTime day) {
    final loc = location;
    if (loc == null) return null;
    try {
      return _engine.compute(loc, settings, day.year, day.month, day.day);
    } on Failure catch (e) {
      error = e.message;
      return null;
    }
  }

  /// Local calendar date at the active location.
  DateTime get locationToday {
    final n = TimeZones.nowIn(location?.timezone);
    return DateTime(n.year, n.month, n.day);
  }

  void _recomputeToday() {
    error = null;
    today = timesFor(locationToday);
  }

  /// Next obligatory prayer, rolling over into tomorrow after Isha.
  NextPrayer? nextPrayer([DateTime? now]) {
    final n = now ?? DateTime.now();
    final t = today?.nextAfter(n);
    if (t != null) return t;
    final tomorrow = timesFor(locationToday.add(const Duration(days: 1)));
    return tomorrow?.nextAfter(n);
  }

  /// Rebuilds [today] if the location's calendar date changed.
  void refreshIfDayChanged() {
    final t = today;
    final d = locationToday;
    if (location != null &&
        (t == null || t.day != d.day || t.month != d.month)) {
      _recomputeToday();
      notifyListeners();
      reschedule();
    }
  }

  List<DailyPrayerTimes> upcomingDays(int count) {
    final out = <DailyPrayerTimes>[];
    final start = locationToday;
    for (var i = 0; i < count; i++) {
      final t = timesFor(start.add(Duration(days: i)));
      if (t != null) out.add(t);
    }
    return out;
  }

  /// Recalculates the next days locally and registers the alarms.
  Future<void> reschedule({bool isAr = true}) async {
    final loc = location;
    if (loc == null) return;
    final days = upcomingDays(NotificationEngine.horizonDays);
    await _notifications.schedulePrayers(
      days,
      place: loc.name,
      isAr: isAr,
      adhanInstalled: _settings.adhanFileInstalled,
      use24h: _settings.use24h,
    );
    await _notifications.scheduleSuhoor(days, isAr: isAr);
    notifyListeners();
  }

  Future<void> updateNotificationPrefs(
    NotificationPrefs p, {
    bool isAr = true,
  }) async {
    await _notifications.savePrefs(p);
    if (!p.persistent) await _notifications.cancelPersistent();
    await reschedule(isAr: isAr);
  }

  /// Compares the local result with AlAdhan (when allowed). Never changes the
  /// displayed result by itself.
  Future<void> runAccuracyCheck() async {
    final loc = location;
    if (loc == null) return;
    final d = locationToday;
    report = await _accuracy.evaluate(
      loc,
      settings,
      d.year,
      d.month,
      d.day,
      allowOnline: _settings.allowOnlinePrayer,
    );
    notifyListeners();
  }

  /// Applies the minute offsets suggested by the comparison (user action only).
  Future<void> applySuggestedAdjustments() async {
    final r = report;
    if (r == null) return;
    final merged = Map<String, int>.from(settings.adjustments);
    r.suggestedAdjustments.forEach((k, v) => merged[k] = (merged[k] ?? 0) + v);
    await updateSettings(settings.copyWith(adjustments: merged));
  }

  // ------------------------------------------------------------ smart travel

  /// ALOUNI SMART TRAVEL: called when the app resumes. Uses the last known
  /// position (no GPS wake-up) and the device time zone to detect a trip.
  Future<void> checkTravel() async {
    if (!_settings.smartTravel) return;
    final loc = location;
    if (loc == null) return;
    String? deviceTz;
    try {
      deviceTz = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {}
    final lastTz = _prefs.getString(PrefKeys.lastDeviceTimezone);
    final fix = await _location.lastKnown();
    var moved = false;
    if (fix != null) {
      moved =
          GeoMath.distanceKm(
            loc.latitude,
            loc.longitude,
            fix.latitude,
            fix.longitude,
          ) >
          40;
    }
    final tzChanged = deviceTz != null && lastTz != null && deviceTz != lastTz;
    if (deviceTz != null) {
      await _prefs.setString(PrefKeys.lastDeviceTimezone, deviceTz);
    }
    if (!moved && !tzChanged) return;
    if (moved && fix != null && deviceTz != null) {
      travelMessage =
          'Location changed: prayer times and alarms were recalculated.';
      await setLocation(
        GeoLocation(
          name:
              'GPS ${fix.latitude.toStringAsFixed(2)}, ${fix.longitude.toStringAsFixed(2)}',
          latitude: fix.latitude,
          longitude: fix.longitude,
          timezone: deviceTz,
          isGps: true,
        ),
      );
    } else if (tzChanged && loc.isGps) {
      travelMessage =
          'Time zone changed to $deviceTz: alarms were recalculated.';
      await setLocation(loc.copyWith(timezone: deviceTz));
    } else {
      await reschedule();
    }
    notifyListeners();
  }

  void clearTravelMessage() {
    travelMessage = null;
    notifyListeners();
  }

  String get methodLabel => _engine.methodLabel(settings);

  static const String sourceName =
      'adhan_dart (local astronomical calculation)';

  String get calcSource => '${AppConstants.appNameEn}: $sourceName';
}
