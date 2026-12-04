import 'package:permission_handler/permission_handler.dart';

/// Snapshot of every permission/restriction relevant to reliable prayer
/// notifications. Values are null when the platform cannot report them.
class ReliabilityPermissions {
  const ReliabilityPermissions({
    this.notifications,
    this.exactAlarms,
    this.batteryOptimizationIgnored,
    this.location,
  });

  final bool? notifications;
  final bool? exactAlarms;
  final bool? batteryOptimizationIgnored;
  final bool? location;
}

/// Wraps permission_handler. Permissions are only requested from explicit user
/// actions, never silently at start-up.
class PermissionService {
  Future<bool?> _granted(Permission p) async {
    try {
      return (await p.status).isGranted;
    } catch (_) {
      return null;
    }
  }

  Future<ReliabilityPermissions> snapshot() async => ReliabilityPermissions(
    notifications: await _granted(Permission.notification),
    exactAlarms: await _granted(Permission.scheduleExactAlarm),
    batteryOptimizationIgnored: await _granted(
      Permission.ignoreBatteryOptimizations,
    ),
    location: await _granted(Permission.locationWhenInUse),
  );

  Future<bool> requestNotifications() async {
    try {
      return (await Permission.notification.request()).isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestExactAlarms() async {
    try {
      return (await Permission.scheduleExactAlarm.request()).isGranted;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system dialog that asks to exempt ALOUNI from battery
  /// optimisation. Only offered as an optional step.
  Future<bool> requestIgnoreBatteryOptimizations() async {
    try {
      return (await Permission.ignoreBatteryOptimizations.request()).isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
