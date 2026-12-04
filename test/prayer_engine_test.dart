import 'package:alouni_islamic/core/errors/failures.dart';
import 'package:alouni_islamic/core/network/http_service.dart';
import 'package:alouni_islamic/core/utilities/geo_math.dart';
import 'package:alouni_islamic/core/utilities/timezones.dart';
import 'package:alouni_islamic/features/prayer_times/data/aladhan_client.dart';
import 'package:alouni_islamic/features/prayer_times/data/local_prayer_engine.dart';
import 'package:alouni_islamic/features/prayer_times/data/prayer_accuracy_system.dart';
import 'package:alouni_islamic/features/prayer_times/domain/prayer_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_helpers.dart';

const makkah = GeoLocation(
  name: 'Makkah',
  latitude: 21.4225,
  longitude: 39.8262,
  timezone: 'Asia/Riyadh',
);

class _FakeAladhan extends AladhanClient {
  _FakeAladhan(this.offsetMinutes) : super(HttpService());
  final int offsetMinutes;

  @override
  Future<OnlinePrayerTimes> fetch(
    GeoLocation loc,
    PrayerSettings s,
    int y,
    int m,
    int d, {
    required double fajrAngle,
    required double ishaAngle,
  }) async {
    final local = const LocalPrayerEngine().compute(loc, s, y, m, d);
    return OnlinePrayerTimes(
      times: {
        for (final e in local.times.entries)
          e.key: e.value.add(Duration(minutes: offsetMinutes)),
      },
      timezone: loc.timezone,
      methodName: 'fake',
    );
  }
}

class _OfflineAladhan extends AladhanClient {
  _OfflineAladhan() : super(HttpService());
  @override
  Future<OnlinePrayerTimes> fetch(
    GeoLocation loc,
    PrayerSettings s,
    int y,
    int m,
    int d, {
    required double fajrAngle,
    required double ishaAngle,
  }) async => throw const NetworkFailure('offline');
}

void main() {
  const engine = LocalPrayerEngine();
  const umm = PrayerSettings(method: 'ummAlQura');

  test('Makkah times are ordered, plausible and need no network', () {
    final t = engine.compute(makkah, umm, 2024, 3, 20);
    expect(t.valid, isTrue);
    final order = PrayerName.values.map((p) => t.times[p]!).toList();
    for (var i = 1; i < order.length; i++) {
      expect(order[i].isAfter(order[i - 1]), isTrue);
    }
    // March equinox in Makkah (UTC+3): Dhuhr about 12:20, sunrise about 06:15.
    final dhuhr = TimeZones.toZone(t.times[PrayerName.dhuhr]!, 'Asia/Riyadh');
    expect(dhuhr.hour, 12);
    expect(dhuhr.minute, inInclusiveRange(10, 30));
    final sunrise = TimeZones.toZone(
      t.times[PrayerName.sunrise]!,
      'Asia/Riyadh',
    );
    expect(sunrise.hour, 6);
  });

  test('Umm al-Qura Isha is 90 minutes after Maghrib', () {
    final t = engine.compute(makkah, umm, 2024, 3, 20);
    final gap = t.times[PrayerName.isha]!
        .difference(t.times[PrayerName.maghrib]!)
        .inMinutes;
    expect(gap, inInclusiveRange(89, 91));
  });

  test('Hanafi Asr is later than standard Asr', () {
    final standard = engine.compute(makkah, umm, 2024, 6, 1);
    final hanafi = engine.compute(
      makkah,
      umm.copyWith(madhab: 'hanafi'),
      2024,
      6,
      1,
    );
    expect(
      hanafi.times[PrayerName.asr]!.isAfter(standard.times[PrayerName.asr]!),
      isTrue,
    );
    expect(hanafi.times[PrayerName.dhuhr], standard.times[PrayerName.dhuhr]);
  });

  test('manual adjustment shifts exactly the chosen prayer', () {
    final base = engine.compute(makkah, umm, 2024, 3, 20);
    final adj = engine.compute(
      makkah,
      umm.copyWith(adjustments: {'fajr': 5}),
      2024,
      3,
      20,
    );
    expect(
      adj.times[PrayerName.fajr]!
          .difference(base.times[PrayerName.fajr]!)
          .inMinutes,
      5,
    );
    expect(adj.times[PrayerName.dhuhr], base.times[PrayerName.dhuhr]);
  });

  test(
    'different methods give different Fajr and the selected method is preserved',
    () {
      final mwl = engine.compute(
        makkah,
        const PrayerSettings(method: 'muslimWorldLeague'),
        2024,
        3,
        20,
      );
      final isna = engine.compute(
        makkah,
        const PrayerSettings(method: 'northAmerica'),
        2024,
        3,
        20,
      );
      expect(
        mwl.times[PrayerName.fajr] == isna.times[PrayerName.fajr],
        isFalse,
      );
      expect(mwl.methodLabel, contains('Muslim World League'));
      expect(isna.methodLabel, contains('North America'));
    },
  );

  test('works worldwide: southern hemisphere, date line and dst zone', () {
    const sydney = GeoLocation(
      name: 'Sydney',
      latitude: -33.87,
      longitude: 151.21,
      timezone: 'Australia/Sydney',
    );
    const auckland = GeoLocation(
      name: 'Auckland',
      latitude: -36.85,
      longitude: 174.76,
      timezone: 'Pacific/Auckland',
    );
    for (final loc in [sydney, auckland]) {
      final t = engine.compute(loc, const PrayerSettings(), 2024, 1, 15);
      expect(t.valid, isTrue, reason: loc.name);
    }
    // Daylight saving: Sydney is UTC+11 in January and UTC+10 in July.
    expect(
      TimeZones.offsetLabel('Australia/Sydney', DateTime.utc(2024, 1, 15)),
      'UTC+11:00',
    );
    expect(
      TimeZones.offsetLabel('Australia/Sydney', DateTime.utc(2024, 7, 15)),
      'UTC+10:00',
    );
  });

  test('invalid coordinates are rejected, never silently calculated', () {
    const bad = GeoLocation(
      name: 'bad',
      latitude: 120,
      longitude: 10,
      timezone: 'UTC',
    );
    expect(
      () => engine.compute(bad, umm, 2024, 3, 20),
      throwsA(isA<InvalidCoordinatesFailure>()),
    );
    expect(GeoMath.isValidCoordinate(0, 181), isFalse);
    expect(GeoMath.isValidCoordinate(-90, -180), isTrue);
  });

  test('high latitude never returns invented or unordered times', () {
    const tromso = GeoLocation(
      name: 'Tromso',
      latitude: 69.65,
      longitude: 18.96,
      timezone: 'Europe/Oslo',
    );
    final t = engine.compute(
      tromso,
      const PrayerSettings(highLatitude: 'seventh'),
      2024,
      6,
      21,
    );
    expect(t.highLatitudeNote, isNotNull);
    if (t.valid) {
      final order = PrayerName.values.map((p) => t.times[p]!).toList();
      for (var i = 1; i < order.length; i++) {
        expect(order[i].isAfter(order[i - 1]), isTrue);
      }
    } else {
      expect(t.warnings, isNotEmpty);
    }
    expect(
      engine
          .buildParameters(const PrayerSettings(), 55)
          .highLatitudeRule
          .toString(),
      contains('seventh'),
    );
    expect(
      engine
          .buildParameters(const PrayerSettings(), 30)
          .highLatitudeRule
          .toString(),
      contains('middle'),
    );
  });

  test('Qibla bearing matches known values', () {
    expect(engine.qiblaBearing(51.5074, -0.1278), closeTo(119, 1.5)); // London
    expect(
      engine.qiblaBearing(40.7128, -74.0060),
      closeTo(58.5, 1.5),
    ); // New York
    expect(engine.qiblaBearing(24.7136, 46.6753), closeTo(244.5, 2)); // Riyadh
    expect(
      GeoMath.distanceKm(51.5074, -0.1278, 21.4225, 39.8262),
      closeTo(4790, 60),
    );
  });

  test('settings round trip through JSON', () {
    const s = PrayerSettings(
      method: 'karachi',
      madhab: 'hanafi',
      highLatitude: 'angle',
      customFajrAngle: 17.5,
      adjustments: {'isha': -3},
    );
    final back = PrayerSettings.fromJson(s.toJson());
    expect(back.method, 'karachi');
    expect(back.madhab, 'hanafi');
    expect(back.customFajrAngle, 17.5);
    expect(back.adjustmentFor(PrayerName.isha), -3);
  });

  test('next prayer logic', () {
    final t = engine.compute(makkah, umm, 2024, 3, 20);
    final afterFajr = t.times[PrayerName.fajr]!.add(const Duration(minutes: 1));
    expect(t.nextAfter(afterFajr)!.name, PrayerName.dhuhr);
    expect(t.currentAt(afterFajr), PrayerName.fajr);
    expect(
      t.nextAfter(t.times[PrayerName.isha]!.add(const Duration(minutes: 1))),
      isNull,
    );
  });

  group('accuracy system', () {
    test(
      'flags significant online differences but never changes the local result',
      () async {
        final db = await openTestDb();
        addTearDown(db.close);
        final sys = PrayerAccuracySystem(engine, _FakeAladhan(10), db);
        final report = await sys.evaluate(
          makkah,
          umm,
          2024,
          3,
          20,
          allowOnline: true,
        );
        expect(report.onlineAvailable, isTrue);
        expect(report.hasSignificantDifference, isTrue);
        expect(report.suggestedAdjustments['fajr'], 10);
        final local = engine.compute(makkah, umm, 2024, 3, 20);
        expect(
          report.local!.times[PrayerName.fajr],
          local.times[PrayerName.fajr],
        );
        expect((await sys.recentLogs()).any((e) => e.level == 'warn'), isTrue);
      },
    );

    test('matching sources produce no discrepancy', () async {
      final db = await openTestDb();
      addTearDown(db.close);
      final report = await PrayerAccuracySystem(
        engine,
        _FakeAladhan(1),
        db,
      ).evaluate(makkah, umm, 2024, 3, 20, allowOnline: true);
      expect(report.hasAnyDifference, isFalse);
    });

    test(
      'offline: still returns the local calculation and explains why',
      () async {
        final db = await openTestDb();
        addTearDown(db.close);
        final report = await PrayerAccuracySystem(
          engine,
          _OfflineAladhan(),
          db,
        ).evaluate(makkah, umm, 2024, 3, 20, allowOnline: true);
        expect(report.local, isNotNull);
        expect(report.onlineAvailable, isFalse);
        expect(report.messages.join(), contains('unavailable'));
      },
    );

    test('invalid coordinates are reported', () async {
      final db = await openTestDb();
      addTearDown(db.close);
      const bad = GeoLocation(
        name: 'x',
        latitude: 99,
        longitude: 0,
        timezone: 'UTC',
      );
      final report = await PrayerAccuracySystem(
        engine,
        _OfflineAladhan(),
        db,
      ).evaluate(bad, umm, 2024, 3, 20, allowOnline: false);
      expect(report.invalidCoordinates, isTrue);
      expect(report.local, isNull);
    });
  });

  test('AlAdhan request URL carries method, school and high-latitude rule', () {
    final client = AladhanClient(HttpService());
    final url = client.buildUrl(
      makkah,
      umm.copyWith(madhab: 'hanafi'),
      2024,
      3,
      20,
      fajrAngle: 18.5,
      ishaAngle: 0,
    );
    expect(url, contains('/timings/20-03-2024'));
    expect(url, contains('method=4'));
    expect(url, contains('school=1'));
    expect(url, contains('latitudeAdjustmentMethod=1'));
  });
}
