import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/domain_enums.dart';

/// Platform bridge for Android background rest-timer cues and headset probing.
abstract interface class RestAudioBridge {
  Future<bool> startRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  });

  Future<bool> updateRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  });

  Future<bool> cancelRestTimer();

  Future<bool> playPreviewCue({
    required RestAlertMode alertMode,
    required bool vibrate,
  });

  Future<bool> isHeadsetConnected();
}

/// MethodChannel implementation backed by `ironlog/audio`.
///
/// Hosts without the native plugin (tests, desktop, or unsupported platforms)
/// catch [MissingPluginException] / [PlatformException] and return `false` so
/// workout timing never fails.
class MethodChannelRestAudioService implements RestAudioBridge {
  const MethodChannelRestAudioService([this._channel = _defaultChannel]);

  static const MethodChannel _defaultChannel = MethodChannel('ironlog/audio');

  final MethodChannel _channel;

  @override
  Future<bool> startRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) => _invokeBool('startRestTimer', {
    'endTimeEpochMs': endTimeUtc.toUtc().millisecondsSinceEpoch,
    'alertMode': alertMode.name,
    'vibrate': vibrate,
  });

  @override
  Future<bool> updateRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) => _invokeBool('updateRestTimer', {
    'endTimeEpochMs': endTimeUtc.toUtc().millisecondsSinceEpoch,
    'alertMode': alertMode.name,
    'vibrate': vibrate,
  });

  @override
  Future<bool> cancelRestTimer() => _invokeBool('cancelRestTimer');

  @override
  Future<bool> playPreviewCue({
    required RestAlertMode alertMode,
    required bool vibrate,
  }) => _invokeBool('playPreviewCue', {
    'alertMode': alertMode.name,
    'vibrate': vibrate,
  });

  @override
  Future<bool> isHeadsetConnected() => _invokeBool('isHeadsetConnected');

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
    } on Object {
      // Headless hosts without a bound binary messenger must degrade safely.
      return false;
    }
  }
}

final restAudioBridgeProvider = Provider<RestAudioBridge>(
  (ref) => const MethodChannelRestAudioService(),
);
