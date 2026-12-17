import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Snapshot of Android background keep-alive & rest-timer wakeup permissions.
class BackgroundPermissionStatus {
  const BackgroundPermissionStatus({
    required this.supported,
    required this.notificationsGranted,
    required this.exactAlarmGranted,
    required this.batteryOptimizationIgnored,
    required this.isSamsung,
    required this.sdkInt,
  });

  const BackgroundPermissionStatus.unsupported()
    : supported = false,
      notificationsGranted = true,
      exactAlarmGranted = true,
      batteryOptimizationIgnored = true,
      isSamsung = false,
      sdkInt = 0;

  factory BackgroundPermissionStatus.fromMap(Map<Object?, Object?> raw) =>
      BackgroundPermissionStatus(
        supported: raw['supported'] == true,
        notificationsGranted: raw['notificationsGranted'] != false,
        exactAlarmGranted: raw['exactAlarmGranted'] != false,
        batteryOptimizationIgnored: raw['batteryOptimizationIgnored'] != false,
        isSamsung: raw['isSamsung'] == true,
        sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 0,
      );

  final bool supported;
  final bool notificationsGranted;
  final bool exactAlarmGranted;
  final bool batteryOptimizationIgnored;
  final bool isSamsung;
  final int sdkInt;

  bool get allGranted =>
      !supported ||
      (notificationsGranted &&
          exactAlarmGranted &&
          batteryOptimizationIgnored);

  int get missingCount => supported
      ? (notificationsGranted ? 0 : 1) +
            (exactAlarmGranted ? 0 : 1) +
            (batteryOptimizationIgnored ? 0 : 1)
      : 0;

  List<String> get missingLabels => [
    if (!notificationsGranted) '通知权限',
    if (!exactAlarmGranted) '闹钟与精确提醒',
    if (!batteryOptimizationIgnored) '电池不受限制',
  ];

  @override
  bool operator ==(Object other) =>
      other is BackgroundPermissionStatus &&
      other.supported == supported &&
      other.notificationsGranted == notificationsGranted &&
      other.exactAlarmGranted == exactAlarmGranted &&
      other.batteryOptimizationIgnored == batteryOptimizationIgnored &&
      other.isSamsung == isSamsung &&
      other.sdkInt == sdkInt;

  @override
  int get hashCode => Object.hash(
    supported,
    notificationsGranted,
    exactAlarmGranted,
    batteryOptimizationIgnored,
    isSamsung,
    sdkInt,
  );
}

/// Platform bridge for checking and opening Android keep-alive permissions.
abstract interface class BackgroundPermissionBridge {
  Future<BackgroundPermissionStatus> getPermissionStatus();

  Future<bool> requestNotificationPermission({
    bool openSettingsFallback = true,
  });

  Future<bool> openNotificationSettings();

  Future<bool> openExactAlarmSettings();

  Future<bool> requestIgnoreBatteryOptimizations();

  Future<bool> openAppDetailsSettings();
}

/// MethodChannel implementation backed by `ironlog/permissions`.
///
/// Hosts without the native plugin (widget tests, desktop) catch
/// [MissingPluginException] / [PlatformException] and return
/// [BackgroundPermissionStatus.unsupported] so non-Android test suites remain
/// unaffected unless overridden.
class MethodChannelBackgroundPermissionService
    implements BackgroundPermissionBridge {
  const MethodChannelBackgroundPermissionService([
    this._channel = _defaultChannel,
  ]);

  static const MethodChannel _defaultChannel = MethodChannel(
    'ironlog/permissions',
  );

  final MethodChannel _channel;

  @override
  Future<BackgroundPermissionStatus> getPermissionStatus() async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        'getPermissionStatus',
      );
      if (raw == null) return const BackgroundPermissionStatus.unsupported();
      return BackgroundPermissionStatus.fromMap(raw);
    } on MissingPluginException {
      return const BackgroundPermissionStatus.unsupported();
    } on PlatformException {
      return const BackgroundPermissionStatus.unsupported();
    }
  }

  @override
  Future<bool> requestNotificationPermission({
    bool openSettingsFallback = true,
  }) => _invokeBool('requestNotificationPermission', {
    'openSettingsFallback': openSettingsFallback,
  });

  @override
  Future<bool> openNotificationSettings() =>
      _invokeBool('openNotificationSettings');

  @override
  Future<bool> openExactAlarmSettings() =>
      _invokeBool('openExactAlarmSettings');

  @override
  Future<bool> requestIgnoreBatteryOptimizations() =>
      _invokeBool('requestIgnoreBatteryOptimizations');

  @override
  Future<bool> openAppDetailsSettings() =>
      _invokeBool('openAppDetailsSettings');

  Future<bool> _invokeBool(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      final result = await _channel.invokeMethod<bool>(method, arguments);
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

final backgroundPermissionBridgeProvider = Provider<BackgroundPermissionBridge>(
  (ref) => const MethodChannelBackgroundPermissionService(),
);
