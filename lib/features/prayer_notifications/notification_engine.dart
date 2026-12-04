import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants/app_constants.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/utilities/formatters.dart';
import '../../core/utilities/timezones.dart';
import '../prayer_times/domain/prayer_models.dart';

/// How a prayer is announced.
enum AlertMode {
  adhan('الأذان كاملاً', 'Full Adhan'),
  short('تنبيه قصير', 'Short notification'),
  silent('صامت', 'Silent'),
  off('معطل', 'Off');

  const AlertMode(this.ar, this.en);
  final String ar;
  final String en;
}

class NotificationPrefs {
  const NotificationPrefs({
    this.modes = const {},
    this.reminderMinutes = const [],
    this.persistent = false,
    this.suhoorMinutes = 0,
  });

  /// PrayerName.name -> AlertMode.name. Missing keys default to `short`.
  final Map<String, String> modes;

  /// Pre-prayer reminders in minutes before each enabled prayer (max 2).
  final List<int> reminderMinutes;
  final bool persistent;

  /// 0 = no Suhoor reminder, otherwise minutes before Fajr (Ramadan).
  final int suhoorMinutes;

  AlertMode modeFor(PrayerName p) => AlertMode.values.firstWhere(
    (m) => m.name == modes[p.name],
    orElse: () => AlertMode.short,
  );

  NotificationPrefs copyWith({
    Map<String, String>? modes,
    List<int>? reminderMinutes,
    bool? persistent,
    int? suhoorMinutes,
  }) => NotificationPrefs(
    modes: modes ?? this.modes,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    persistent: persistent ?? this.persistent,
    suhoorMinutes: suhoorMinutes ?? this.suhoorMinutes,
  );

  Map<String, dynamic> toJson() => {
    'modes': modes,
    'reminders': reminderMinutes,
    'persistent': persistent,
    'suhoor': suhoorMinutes,
  };

  factory NotificationPrefs.fromJson(Map<String, dynamic> j) =>
      NotificationPrefs(
        modes: {
          for (final e in ((j['modes'] ?? {}) as Map).entries)
            e.key as String: e.value as String,
        },
        reminderMinutes: [
          for (final v in (j['reminders'] ?? const []) as List)
            (v as num).toInt(),
        ],
        persistent: (j['persistent'] ?? false) as bool,
        suhoorMinutes: ((j['suhoor'] ?? 0) as num).toInt(),
      );
}

/// What the last scheduling pass actually did (shown on the reliability screen).
class ScheduleStatus {
  const ScheduleStatus({
    this.scheduledAt,
    this.count = 0,
    this.exact = false,
    this.firstAt,
    this.lastAt,
    this.errors = 0,
    this.place = '',
    this.message = '',
  });

  final DateTime? scheduledAt;
  final int count;
  final bool exact;
  final DateTime? firstAt;
  final DateTime? lastAt;
  final int errors;
  final String place;
  final String message;

  Map<String, dynamic> toJson() => {
    'at': scheduledAt?.millisecondsSinceEpoch,
    'count': count,
    'exact': exact,
    'first': firstAt?.millisecondsSinceEpoch,
    'last': lastAt?.millisecondsSinceEpoch,
    'errors': errors,
    'place': place,
    'message': message,
  };

  factory ScheduleStatus.fromJson(Map<String, dynamic> j) {
    DateTime? d(String k) =>
        j[k] == null ? null : DateTime.fromMillisecondsSinceEpoch(j[k] as int);
    return ScheduleStatus(
      scheduledAt: d('at'),
      count: (j['count'] ?? 0) as int,
      exact: (j['exact'] ?? false) as bool,
      firstAt: d('first'),
      lastAt: d('last'),
      errors: (j['errors'] ?? 0) as int,
      place: (j['place'] ?? '') as String,
      message: (j['message'] ?? '') as String,
    );
  }
}

class ChannelInfo {
  const ChannelInfo(this.id, this.name, this.importance);
  final String id;
  final String name;
  final Importance importance;
  bool get blocked => importance == Importance.none;
}

/// ALOUNI PRAYER NOTIFICATION ENGINE
///
/// Reliability design (best effort - Android vendors may still restrict apps):
///  * Prayer times are computed locally, so nothing needs the internet when an
///    alarm fires.
///  * Each notification is registered with the platform AlarmManager through
///    `zonedSchedule` using `exactAllowWhileIdle` when the user granted the
///    exact-alarm permission (fallback: `inexactAllowWhileIdle`).
///  * flutter_local_notifications re-registers pending alarms after a reboot
///    or app update through its boot/package receivers (declared by the CI
///    manifest patch). The app also re-plans on every launch/resume and
///    whenever location, time zone, settings or permissions change.
///  * No periodic timers, no continuous background service, no wake locks.
class NotificationEngine {
  NotificationEngine(this._store);

  final PrefsStore _store;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _adhanChannelReady = false;
  NotificationPrefs prefs = const NotificationPrefs();
  ScheduleStatus status = const ScheduleStatus();
  String? launchPayload;

  static const int _prayerBase = 1000;
  static const int _reminderBase = 2000;
  static const int _suhoorBase = 3000;
  static const int _personalBase = 4000;
  static const int _persistentNow = 9000;
  static const int _persistentBase = 9100;

  static const int horizonDays = 7;

  void loadPrefs() {
    final p = _store.getJson(PrefKeys.notificationPrefs);
    if (p != null) prefs = NotificationPrefs.fromJson(p);
    final s = _store.getJson(PrefKeys.scheduleStatus);
    if (s != null) status = ScheduleStatus.fromJson(s);
  }

  Future<void> savePrefs(NotificationPrefs p) async {
    prefs = p;
    await _store.setJson(PrefKeys.notificationPrefs, p.toJson());
  }

  Future<void> init({
    required bool adhanInstalled,
    void Function(String? payload)? onTap,
  }) async {
    loadPrefs();
    TimeZones.ensureInitialized();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      TimeZones.setLocal(info.identifier);
      await _store.setString(PrefKeys.lastDeviceTimezone, info.identifier);
    } catch (_) {
      // Keep tz.local (UTC) when the platform call is unavailable.
    }
    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (r) =>
            onTap?.call(r.actionId == 'open_settings' ? 'settings' : r.payload),
      );
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        launchPayload = details?.notificationResponse?.payload;
      }
      await ensureChannels(adhanInstalled: adhanInstalled);
      _initialized = true;
    } on MissingPluginException {
      _initialized = false;
    } catch (_) {
      _initialized = false;
    }
  }

  bool get isReady => _initialized;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> ensureChannels({required bool adhanInstalled}) async {
    final a = _android;
    if (a == null) return;
    if (adhanInstalled && !_adhanChannelReady) {
      await a.createNotificationChannel(
        const AndroidNotificationChannel(
          AppConstants.channelAdhan,
          'Adhan',
          description: 'Full Adhan at prayer time',
          importance: Importance.max,
          sound: RawResourceAndroidNotificationSound('adhan'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      _adhanChannelReady = true;
    }
    await a.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.channelShort,
        'Prayer notifications',
        description: 'Short notification at prayer time',
        importance: Importance.high,
      ),
    );
    await a.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.channelSilent,
        'Silent prayer notifications',
        description: 'Prayer time notification without sound',
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: false,
      ),
    );
    await a.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.channelReminder,
        'Pre-prayer reminders',
        description: 'Reminders before prayer time',
        importance: Importance.defaultImportance,
      ),
    );
    await a.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.channelPersistent,
        'Next prayer',
        description: 'Ongoing notification with the next prayer and countdown',
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
      ),
    );
    await a.createNotificationChannel(
      const AndroidNotificationChannel(
        AppConstants.channelPersonal,
        'Personal reminders',
        description: 'Reminders you created (Suhoor, worship goals ...)',
        importance: Importance.defaultImportance,
      ),
    );
  }

  // ---------------------------------------------------------------- status

  Future<bool> notificationsEnabled() async {
    try {
      return await _android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> canScheduleExact() async {
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      return await _android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestExactAlarmPermission() async {
    try {
      return await _android?.requestExactAlarmsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<int> pendingCount() async {
    try {
      return (await _plugin.pendingNotificationRequests()).length;
    } catch (_) {
      return 0;
    }
  }

  Future<List<ChannelInfo>> channelStatus() async {
    try {
      final list = await _android?.getNotificationChannels() ?? const [];
      return [
        for (final c in list)
          if (c.id.startsWith('alouni_'))
            ChannelInfo(c.id, c.name, c.importance),
      ];
    } catch (_) {
      return const [];
    }
  }

  // ------------------------------------------------------------ scheduling

  NotificationDetails _details(AlertMode mode, bool adhanInstalled) {
    final useAdhan = mode == AlertMode.adhan && adhanInstalled;
    final channel = switch (mode) {
      AlertMode.adhan when useAdhan => AppConstants.channelAdhan,
      AlertMode.silent => AppConstants.channelSilent,
      _ => AppConstants.channelShort,
    };
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        useAdhan
            ? 'Adhan'
            : mode == AlertMode.silent
            ? 'Silent prayer notifications'
            : 'Prayer notifications',
        importance: mode == AlertMode.silent
            ? Importance.defaultImportance
            : Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        playSound: mode != AlertMode.silent,
        sound: useAdhan
            ? const RawResourceAndroidNotificationSound('adhan')
            : null,
        audioAttributesUsage: useAdhan
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        enableVibration: mode != AlertMode.silent,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  Future<void> _cancelRange(int from, int to) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= from && p.id < to) await _plugin.cancel(p.id);
    }
  }

  /// Plans the next [horizonDays] days of prayer alerts. Always based on the
  /// locally calculated [days]; no network access is required.
  Future<ScheduleStatus> schedulePrayers(
    List<DailyPrayerTimes> days, {
    required String place,
    required bool isAr,
    required bool adhanInstalled,
    required bool use24h,
  }) async {
    if (!_initialized) {
      status = ScheduleStatus(
        scheduledAt: DateTime.now(),
        place: place,
        message: 'Notifications are not available on this platform.',
      );
      return status;
    }
    await ensureChannels(adhanInstalled: adhanInstalled);
    await _cancelRange(_prayerBase, _suhoorBase);
    await _cancelRange(_persistentBase, _persistentBase + 100);

    final canExact = await canScheduleExact();
    final mode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = DateTime.now();
    var count = 0;
    var errors = 0;
    DateTime? first;
    DateTime? last;

    Future<void> plan(
      int id,
      DateTime at,
      String title,
      String body,
      NotificationDetails details,
      String payload,
    ) async {
      if (!at.isAfter(now.add(const Duration(seconds: 2)))) return;
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          tz.TZDateTime.from(at, tz.UTC),
          details,
          androidScheduleMode: mode,
          payload: payload,
        );
        count++;
        first = (first == null || at.isBefore(first!)) ? at : first;
        last = (last == null || at.isAfter(last!)) ? at : last;
      } on PlatformException {
        errors++;
      } catch (_) {
        errors++;
      }
    }

    for (var d = 0; d < days.length && d < horizonDays; d++) {
      final day = days[d];
      for (var i = 0; i < PrayerName.obligatory.length; i++) {
        final p = PrayerName.obligatory[i];
        final at = day.times[p];
        final alert = prefs.modeFor(p);
        if (at == null || alert == AlertMode.off || !day.valid) continue;
        final clock = formatClock(
          TimeZones.toZone(at, day.timezone),
          h24: use24h,
        );
        await plan(
          _prayerBase + d * 10 + i,
          at,
          isAr ? 'حان وقت صلاة ${p.ar}' : "It's time for ${p.en}",
          isAr ? '$place - $clock' : '$place - $clock',
          _details(alert, adhanInstalled),
          'prayer:${p.name}',
        );
        for (var k = 0; k < prefs.reminderMinutes.length && k < 2; k++) {
          final m = prefs.reminderMinutes[k];
          await plan(
            _reminderBase + (d * 10 + i) * 2 + k,
            at.subtract(Duration(minutes: m)),
            isAr ? '${p.ar} بعد $m دقيقة' : '${p.en} in $m minutes',
            '$place - $clock',
            const NotificationDetails(
              android: AndroidNotificationDetails(
                AppConstants.channelReminder,
                'Pre-prayer reminders',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
              ),
            ),
            'reminder:${p.name}',
          );
        }
      }
    }

    await _schedulePersistentChain(
      days,
      place: place,
      isAr: isAr,
      use24h: use24h,
    );

    status = ScheduleStatus(
      scheduledAt: DateTime.now(),
      count: count,
      exact: canExact,
      firstAt: first,
      lastAt: last,
      errors: errors,
      place: place,
      message: canExact
          ? 'Exact alarms (AlarmManager exactAllowWhileIdle).'
          : 'Exact-alarm permission missing: using inexact alarms (may be delayed).',
    );
    await _store.setJson(PrefKeys.scheduleStatus, status.toJson());
    return status;
  }

  /// Ongoing "next prayer" notification. Each interval is registered as its own
  /// alarm that replaces the previous one when it times out, so no background
  /// service is needed. It is informative only: it does not guarantee Adhan.
  Future<void> _schedulePersistentChain(
    List<DailyPrayerTimes> days, {
    required String place,
    required bool isAr,
    required bool use24h,
  }) async {
    await _plugin.cancel(_persistentNow);
    if (!prefs.persistent) return;

    final entries = <MapEntry<PrayerName, DateTime>>[];
    for (final day in days.take(horizonDays)) {
      for (final p in PrayerName.obligatory) {
        final t = day.times[p];
        if (t != null) entries.add(MapEntry(p, t));
      }
    }
    entries.sort((a, b) => a.value.compareTo(b.value));
    final now = DateTime.now();
    final zone = days.isEmpty ? null : days.first.timezone;

    NotificationDetails details(DateTime next, Duration timeout) =>
        NotificationDetails(
          android: AndroidNotificationDetails(
            AppConstants.channelPersistent,
            'Next prayer',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            playSound: false,
            enableVibration: false,
            showWhen: true,
            when: next.millisecondsSinceEpoch,
            usesChronometer: true,
            chronometerCountDown: true,
            timeoutAfter: timeout.inMilliseconds,
            category: AndroidNotificationCategory.status,
            actions: [
              AndroidNotificationAction(
                'open_settings',
                isAr ? 'إعدادات الصلاة' : 'Prayer settings',
                showsUserInterface: true,
              ),
              AndroidNotificationAction(
                'open_app',
                isAr ? 'فتح التطبيق' : 'Open app',
                showsUserInterface: true,
              ),
            ],
          ),
        );

    String title(PrayerName p) =>
        isAr ? 'الصلاة القادمة: ${p.ar}' : 'Next prayer: ${p.en}';
    String body(DateTime t) =>
        '${formatClock(TimeZones.toZone(t, zone), h24: use24h)} - $place';

    for (var k = 0; k < entries.length && k < 40; k++) {
      final e = entries[k];
      final next = k + 1 < entries.length ? entries[k + 1] : null;
      if (next != null && e.value.isAfter(now)) {
        // At e.value the *following* prayer becomes "next".
        try {
          await _plugin.zonedSchedule(
            _persistentBase + k,
            title(next.key),
            body(next.value),
            tz.TZDateTime.from(e.value, tz.UTC),
            details(next.value, next.value.difference(e.value)),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'persistent',
          );
        } catch (_) {}
      }
    }
    for (final e in entries) {
      if (e.value.isAfter(now)) {
        final remaining = e.value.difference(now);
        await _plugin.show(
          _persistentNow,
          title(e.key),
          body(e.value),
          details(e.value, remaining),
          payload: 'persistent',
        );
        break;
      }
    }
  }

  Future<void> cancelPersistent() async {
    try {
      await _plugin.cancel(_persistentNow);
      await _cancelRange(_persistentBase, _persistentBase + 100);
    } catch (_) {}
  }

  // ------------------------------------------------- Suhoor & personal items

  Future<void> scheduleSuhoor(
    List<DailyPrayerTimes> days, {
    required bool isAr,
  }) async {
    if (!_initialized) return;
    await _cancelRange(_suhoorBase, _personalBase);
    if (prefs.suhoorMinutes <= 0) return;
    final now = DateTime.now();
    for (var d = 0; d < days.length && d < horizonDays; d++) {
      final fajr = days[d].times[PrayerName.fajr];
      if (fajr == null) continue;
      final at = fajr.subtract(Duration(minutes: prefs.suhoorMinutes));
      if (!at.isAfter(now)) continue;
      try {
        await _plugin.zonedSchedule(
          _suhoorBase + d,
          isAr ? 'تذكير السحور' : 'Suhoor reminder',
          isAr
              ? 'يبقى ${prefs.suhoorMinutes} دقيقة على أذان الفجر'
              : 'Fajr is in ${prefs.suhoorMinutes} minutes',
          tz.TZDateTime.from(at, tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              AppConstants.channelPersonal,
              'Personal reminders',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'suhoor',
        );
      } catch (_) {}
    }
  }

  /// Daily repeating personal reminder at a fixed local wall-clock time.
  Future<void> scheduleDailyReminder(
    int reminderId,
    String title,
    String body,
    int hour,
    int minute,
  ) async {
    if (!_initialized) return;
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
    await _plugin.zonedSchedule(
      _personalBase + reminderId,
      title,
      body,
      at,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          AppConstants.channelPersonal,
          'Personal reminders',
          importance: Importance.defaultImportance,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'reminder',
    );
  }

  Future<void> cancelReminder(int reminderId) async {
    if (!_initialized) return;
    await _plugin.cancel(_personalBase + reminderId);
  }

  // --------------------------------------------------------------- testing

  Future<void> showTest({required bool isAr}) async {
    if (!_initialized) return;
    await _plugin.show(
      9990,
      isAr ? 'اختبار العوني' : 'ALOUNI test',
      isAr
          ? 'التنبيهات تعمل على هذا الجهاز.'
          : 'Notifications work on this device.',
      _details(AlertMode.short, false),
    );
  }

  /// Schedules a test alarm to confirm the scheduling path while the app is closed.
  Future<DateTime?> scheduleTestIn(Duration delay, {required bool isAr}) async {
    if (!_initialized) return null;
    final at = DateTime.now().add(delay);
    final exact = await canScheduleExact();
    await _plugin.zonedSchedule(
      9991,
      isAr ? 'اختبار الجدولة' : 'Scheduling test',
      isAr
          ? 'وصل هذا التنبيه المجدول بنجاح.'
          : 'This scheduled alert was delivered.',
      tz.TZDateTime.from(at, tz.UTC),
      _details(AlertMode.short, false),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return at;
  }

  Future<void> cancelEverything() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
    status = const ScheduleStatus();
    await _store.remove(PrefKeys.scheduleStatus);
  }

  String exportStatusJson() =>
      const JsonEncoder.withIndent('  ').convert(status.toJson());
}
