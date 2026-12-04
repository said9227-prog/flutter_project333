import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// IANA time-zone helpers (full tz database, including historical and future
/// daylight-saving rules, bundled with the `timezone` package - works offline).
class TimeZones {
  TimeZones._();

  static bool _ready = false;

  static void ensureInitialized() {
    if (_ready) return;
    tzdata.initializeTimeZones();
    _ready = true;
  }

  static tz.Location? tryLocation(String? name) {
    ensureInitialized();
    if (name == null || name.isEmpty) return null;
    try {
      return tz.getLocation(name);
    } catch (_) {
      return null;
    }
  }

  /// Falls back to the device zone (tz.local) for unknown identifiers.
  static tz.Location location(String? name) => tryLocation(name) ?? tz.local;

  static tz.TZDateTime nowIn(String? name) => tz.TZDateTime.now(location(name));

  /// Converts an absolute instant into wall-clock time of [name].
  static tz.TZDateTime toZone(DateTime instant, String? name) =>
      tz.TZDateTime.from(instant, location(name));

  /// Builds an absolute instant from wall-clock fields of [name].
  static tz.TZDateTime wall(
    String? name,
    int y,
    int m,
    int d,
    int h,
    int min,
  ) => tz.TZDateTime(location(name), y, m, d, h, min);

  static List<String> allNames() {
    ensureInitialized();
    final names = tz.timeZoneDatabase.locations.keys.toList()..sort();
    return names;
  }

  static String offsetLabel(String? name, [DateTime? at]) {
    final t = tz.TZDateTime.from(at ?? DateTime.now(), location(name));
    final o = t.timeZoneOffset;
    final sign = o.isNegative ? '-' : '+';
    final h = o.inHours.abs().toString().padLeft(2, '0');
    final m = (o.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return 'UTC$sign$h:$m';
  }

  static void setLocal(String name) {
    ensureInitialized();
    final l = tryLocation(name);
    if (l != null) tz.setLocalLocation(l);
  }
}
