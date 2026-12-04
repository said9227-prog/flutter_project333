import '../../../core/errors/failures.dart';
import '../../../core/storage/app_database.dart';
import '../../../core/utilities/geo_math.dart';
import '../../../core/utilities/timezones.dart';
import '../domain/prayer_models.dart';
import 'aladhan_client.dart';
import 'local_prayer_engine.dart';

enum DiscrepancyLevel { match, minor, significant, unavailable }

class PrayerComparison {
  const PrayerComparison(
    this.prayer,
    this.local,
    this.online,
    this.diffMinutes,
  );
  final PrayerName prayer;
  final DateTime local;
  final DateTime? online;
  final int? diffMinutes;

  DiscrepancyLevel get level {
    final d = diffMinutes;
    if (d == null) return DiscrepancyLevel.unavailable;
    if (d.abs() <= 2) return DiscrepancyLevel.match;
    if (d.abs() <= 5) return DiscrepancyLevel.minor;
    return DiscrepancyLevel.significant;
  }
}

/// Result of the ALOUNI PRAYER ACCURACY SYSTEM for one day.
class AccuracyReport {
  const AccuracyReport({
    required this.local,
    required this.comparisons,
    required this.invalidCoordinates,
    required this.onlineAttempted,
    required this.onlineAvailable,
    required this.onlineFromCache,
    required this.timezoneMismatch,
    required this.methodUnmapped,
    required this.messages,
    required this.checkedAt,
    this.onlineMethodName,
    this.onlineTimezone,
  });

  final DailyPrayerTimes? local;
  final List<PrayerComparison> comparisons;
  final bool invalidCoordinates;
  final bool onlineAttempted;
  final bool onlineAvailable;
  final bool onlineFromCache;
  final bool timezoneMismatch;
  final bool methodUnmapped;
  final List<String> messages;
  final DateTime checkedAt;
  final String? onlineMethodName;
  final String? onlineTimezone;

  bool get hasSignificantDifference =>
      comparisons.any((c) => c.level == DiscrepancyLevel.significant);

  bool get hasAnyDifference => comparisons.any(
    (c) =>
        c.level == DiscrepancyLevel.minor ||
        c.level == DiscrepancyLevel.significant,
  );

  /// Minute offsets that would make the local result match the online one.
  /// Only offered to the user; never applied automatically.
  Map<String, int> get suggestedAdjustments => {
    for (final c in comparisons)
      if (c.diffMinutes != null && c.level != DiscrepancyLevel.match)
        c.prayer.name: c.diffMinutes!,
  };
}

class DiagnosticEntry {
  const DiagnosticEntry(this.time, this.level, this.tag, this.message);
  final DateTime time;
  final String level;
  final String tag;
  final String message;
}

/// ALOUNI PRAYER ACCURACY SYSTEM
///
/// * calculates locally (always works offline),
/// * optionally fetches AlAdhan times for the same method,
/// * compares both and flags method, time-zone and coordinate problems,
/// * records diagnostics,
/// * NEVER silently replaces a valid local result with an online one.
class PrayerAccuracySystem {
  PrayerAccuracySystem(this._engine, this._client, this._db);

  final LocalPrayerEngine _engine;
  final AladhanClient _client;
  final AppDatabase _db;

  Future<AccuracyReport> evaluate(
    GeoLocation loc,
    PrayerSettings settings,
    int y,
    int m,
    int d, {
    required bool allowOnline,
  }) async {
    final messages = <String>[];
    if (!GeoMath.isValidCoordinate(loc.latitude, loc.longitude)) {
      await log(
        'error',
        'accuracy',
        'Invalid coordinates ${loc.latitude},${loc.longitude}',
      );
      return AccuracyReport(
        local: null,
        comparisons: const [],
        invalidCoordinates: true,
        onlineAttempted: false,
        onlineAvailable: false,
        onlineFromCache: false,
        timezoneMismatch: false,
        methodUnmapped: false,
        messages: const ['The coordinates are outside the valid range.'],
        checkedAt: DateTime.now(),
      );
    }
    if (TimeZones.tryLocation(loc.timezone) == null) {
      messages.add(
        'Unknown time zone "${loc.timezone}"; the device zone is used.',
      );
    }

    DailyPrayerTimes? local;
    try {
      local = _engine.compute(loc, settings, y, m, d);
      for (final w in local.warnings) {
        messages.add(w);
        await log('warn', 'engine', w);
      }
    } on Failure catch (e) {
      messages.add(e.message);
      await log('error', 'engine', e.message);
    }

    OnlinePrayerTimes? online;
    var attempted = false;
    if (allowOnline && local != null) {
      attempted = true;
      try {
        final params = _engine.buildParameters(settings, loc.latitude);
        online = await _client.fetch(
          loc,
          settings,
          y,
          m,
          d,
          fajrAngle: params.fajrAngle,
          ishaAngle: params.ishaAngle,
        );
      } on Failure catch (e) {
        messages.add('Online validation unavailable: ${e.message}');
        await log('info', 'online', 'AlAdhan unavailable: ${e.message}');
      }
    }

    final comparisons = <PrayerComparison>[];
    var tzMismatch = false;
    if (local != null) {
      for (final p in PrayerName.values) {
        final lt = local.times[p]!;
        final ot = online?.times[p];
        comparisons.add(
          PrayerComparison(
            p,
            lt,
            ot,
            ot == null ? null : (ot.difference(lt).inSeconds / 60).round(),
          ),
        );
      }
    }
    if (online != null && online.timezone != null) {
      final a = TimeZones.offsetLabel(
        online.timezone,
        local?.times[PrayerName.dhuhr],
      );
      final b = TimeZones.offsetLabel(
        loc.timezone,
        local?.times[PrayerName.dhuhr],
      );
      tzMismatch = a != b;
      if (tzMismatch) {
        messages.add(
          'Time-zone mismatch: the online source places this point in '
          '${online.timezone} ($a) but your location uses ${loc.timezone} ($b). '
          'Check the selected time zone.',
        );
      }
    }
    final unmapped =
        !AladhanClient.methodIds.containsKey(settings.method) ||
        settings.hasCustomAngles;
    if (online != null && unmapped) {
      messages.add(
        'This method has no direct AlAdhan equivalent; the comparison '
        'used the same twilight angles.',
      );
    }

    final report = AccuracyReport(
      local: local,
      comparisons: comparisons,
      invalidCoordinates: false,
      onlineAttempted: attempted,
      onlineAvailable: online != null,
      onlineFromCache: online?.fromCache ?? false,
      timezoneMismatch: tzMismatch,
      methodUnmapped: unmapped,
      messages: messages,
      checkedAt: DateTime.now(),
      onlineMethodName: online?.methodName,
      onlineTimezone: online?.timezone,
    );
    if (report.hasSignificantDifference) {
      await log(
        'warn',
        'accuracy',
        'Significant difference at ${loc.name} (${settings.method}): '
            '${comparisons.where((c) => c.level == DiscrepancyLevel.significant).map((c) => '${c.prayer.name} ${c.diffMinutes}m').join(', ')}',
      );
    }
    return report;
  }

  Future<void> log(String level, String tag, String message) async {
    try {
      await _db.raw.insert('diagnostics', {
        'ts': DateTime.now().millisecondsSinceEpoch,
        'level': level,
        'tag': tag,
        'message': message,
      });
      // Keep the table small.
      await _db.raw.execute(
        'DELETE FROM diagnostics WHERE id NOT IN (SELECT id FROM diagnostics ORDER BY id DESC LIMIT 200)',
      );
    } catch (_) {
      // Diagnostics must never break prayer calculation.
    }
  }

  Future<List<DiagnosticEntry>> recentLogs({int limit = 60}) async {
    final rows = await _db.rows(
      'diagnostics',
      orderBy: 'id DESC',
      limit: limit,
    );
    return [
      for (final r in rows)
        DiagnosticEntry(
          DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
          r['level'] as String,
          r['tag'] as String,
          r['message'] as String,
        ),
    ];
  }

  Future<void> clearLogs() async {
    await _db.remove('diagnostics');
  }
}
