import 'dart:async';

import 'package:flutter/services.dart';

/// Tactile haptic choreography modeled on Neon Motion UI's distinct waveform
/// envelopes (`VibrationEffect.createWaveform` on Android API 26+, gracefully
/// falling back to Flutter's standard [HapticFeedback] on non-Android/test
/// hosts).
abstract final class IronHaptics {
  static const MethodChannel _channel = MethodChannel('ironlog/haptics');

  static void lightClick() =>
      _dispatch('lightClick', HapticFeedback.lightImpact);

  static void selection() =>
      _dispatch('selection', HapticFeedback.selectionClick);

  static void pressStart() =>
      _dispatch('pressStart', HapticFeedback.lightImpact);

  static void heavyPressStart() =>
      _dispatch('heavyPressStart', HapticFeedback.mediumImpact);

  static void releaseAfterPress() =>
      _dispatch('releaseAfterPress', HapticFeedback.selectionClick);

  static void commit() => _dispatch('commit', HapticFeedback.mediumImpact);

  static void prBreakthrough() =>
      _dispatch('prBreakthrough', HapticFeedback.heavyImpact);

  static void dodge() => _dispatch('dodge', HapticFeedback.selectionClick);

  static void dodgeReturn() =>
      _dispatch('dodgeReturn', HapticFeedback.lightImpact);

  static void error() => _dispatch('error', HapticFeedback.heavyImpact);

  static void _dispatch(String type, Future<void> Function() fallback) {
    unawaited(() async {
      try {
        final handled = await _channel.invokeMethod<bool>('play', {
          'type': type,
        });
        if (handled == true) return;
      } on Object {
        // Fallback cleanly on headless widget tests or unsupported platforms.
      }
      try {
        await fallback();
      } on Object {
        // Ignore when binary messenger is absent.
      }
    }());
  }
}
