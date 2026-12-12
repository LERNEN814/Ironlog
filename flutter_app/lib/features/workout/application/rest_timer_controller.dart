import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/rest_audio_service.dart';
import '../../../core/models/domain_enums.dart';
import '../../../core/settings/app_settings.dart';

typedef ClockNow = DateTime Function();

final clockNowProvider = Provider<ClockNow>(
  (ref) => () => DateTime.now().toUtc(),
);

/// Immutable snapshot of the wall-clock-anchored rest timer.
class RestTimerState {
  const RestTimerState({
    required this.isRunning,
    required this.isPaused,
    required this.remainingSeconds,
    required this.totalSeconds,
    this.exerciseId,
    this.endTimeUtc,
    this.justFinished = false,
  });

  const RestTimerState.idle({this.justFinished = false})
    : isRunning = false,
      isPaused = false,
      remainingSeconds = 0,
      totalSeconds = 0,
      exerciseId = null,
      endTimeUtc = null;

  final bool isRunning;
  final bool isPaused;
  final int remainingSeconds;
  final int totalSeconds;
  final String? exerciseId;
  final DateTime? endTimeUtc;
  final bool justFinished;

  /// Whether a rest session is currently active (running or paused).
  bool get isActive => isRunning || isPaused;

  /// Remaining fraction in `0.0..1.0` (`1.0` at full duration, `0.0` at end).
  double get progress {
    if (totalSeconds <= 0) return 0.0;
    return (remainingSeconds / totalSeconds).clamp(0.0, 1.0);
  }

  RestTimerState copyWith({
    bool? isRunning,
    bool? isPaused,
    int? remainingSeconds,
    int? totalSeconds,
    String? exerciseId,
    bool clearExerciseId = false,
    DateTime? endTimeUtc,
    bool clearEndTimeUtc = false,
    bool? justFinished,
  }) => RestTimerState(
    isRunning: isRunning ?? this.isRunning,
    isPaused: isPaused ?? this.isPaused,
    remainingSeconds: remainingSeconds ?? this.remainingSeconds,
    totalSeconds: totalSeconds ?? this.totalSeconds,
    exerciseId: clearExerciseId ? null : (exerciseId ?? this.exerciseId),
    endTimeUtc: clearEndTimeUtc ? null : (endTimeUtc ?? this.endTimeUtc),
    justFinished: justFinished ?? this.justFinished,
  );

  @override
  bool operator ==(Object other) =>
      other is RestTimerState &&
      other.isRunning == isRunning &&
      other.isPaused == isPaused &&
      other.remainingSeconds == remainingSeconds &&
      other.totalSeconds == totalSeconds &&
      other.exerciseId == exerciseId &&
      other.endTimeUtc == endTimeUtc &&
      other.justFinished == justFinished;

  @override
  int get hashCode => Object.hash(
    isRunning,
    isPaused,
    remainingSeconds,
    totalSeconds,
    exerciseId,
    endTimeUtc,
    justFinished,
  );

  @override
  String toString() =>
      'RestTimerState(isRunning: $isRunning, isPaused: $isPaused, '
      'remainingSeconds: $remainingSeconds, totalSeconds: $totalSeconds, '
      'exerciseId: $exerciseId, endTimeUtc: $endTimeUtc, '
      'justFinished: $justFinished)';
}

/// Riverpod controller for the wall-clock-anchored rest countdown (`-30s/+30s`).
class RestTimerController extends Notifier<RestTimerState> {
  static const Duration _tickInterval = Duration(milliseconds: 250);

  late RestAudioBridge _audioBridge;
  late ClockNow _clock;
  Timer? _ticker;
  RestAlertMode _alertMode = RestAlertMode.headphoneOnly;
  bool _vibrate = true;

  @override
  RestTimerState build() {
    _audioBridge = ref.watch(restAudioBridgeProvider);
    _clock = ref.watch(clockNowProvider);
    ref.onDispose(_stopTicker);
    return const RestTimerState.idle();
  }

  /// Starts (or restarts) a rest countdown anchored to UTC wall clock.
  Future<void> start(
    int seconds, {
    String? exerciseId,
    RestAlertMode alertMode = RestAlertMode.headphoneOnly,
    bool vibrate = true,
  }) async {
    _alertMode = alertMode;
    _vibrate = vibrate;
    if (seconds <= 0) {
      await skip();
      return;
    }

    final clamped = seconds.clamp(1, AppSettings.maxRestSeconds);
    final now = _clock().toUtc();
    final endTimeUtc = now.add(Duration(seconds: clamped));

    _startTicker();
    state = RestTimerState(
      isRunning: true,
      isPaused: false,
      remainingSeconds: clamped,
      totalSeconds: clamped,
      exerciseId: exerciseId,
      endTimeUtc: endTimeUtc,
      justFinished: false,
    );
    await _audioBridge.startRestTimer(
      endTimeUtc: endTimeUtc,
      alertMode: alertMode,
      vibrate: vibrate,
    );
  }

  /// Adjusts the active countdown by [delta] seconds (typically `-30` or `+30`).
  ///
  /// Completing via negative adjustment finishes immediately at `0` without
  /// negative values, cancels the foreground countdown service, and plays one
  /// foreground cue.
  Future<void> adjustSeconds(int delta) async {
    if (!state.isActive) return;

    if (state.isRunning && state.endTimeUtc != null) {
      final now = _clock().toUtc();
      final currentRemaining = _remainingSecondsFrom(state.endTimeUtc!, now);
      if (currentRemaining <= 0) {
        await _complete(playForegroundCue: false);
        return;
      }

      final rawNext = currentRemaining + delta;
      if (rawNext <= 0) {
        await _complete(playForegroundCue: true);
        return;
      }

      final maxEnd = now.add(
        const Duration(seconds: AppSettings.maxRestSeconds),
      );
      final candidateEnd = state.endTimeUtc!.add(Duration(seconds: delta));
      final newEnd = candidateEnd.isAfter(maxEnd) ? maxEnd : candidateEnd;
      final nextRemaining = _remainingSecondsFrom(
        newEnd,
        now,
      ).clamp(1, AppSettings.maxRestSeconds);

      state = state.copyWith(
        remainingSeconds: nextRemaining,
        totalSeconds: math.max(state.totalSeconds, nextRemaining),
        endTimeUtc: newEnd,
        justFinished: false,
      );
      await _audioBridge.updateRestTimer(
        endTimeUtc: newEnd,
        alertMode: _alertMode,
        vibrate: _vibrate,
      );
      return;
    }

    // Paused branch.
    final rawNext = state.remainingSeconds + delta;
    if (rawNext <= 0) {
      await _complete(playForegroundCue: true);
      return;
    }

    final nextRemaining = rawNext.clamp(0, AppSettings.maxRestSeconds);
    state = state.copyWith(
      remainingSeconds: nextRemaining,
      totalSeconds: math.max(state.totalSeconds, nextRemaining),
      justFinished: false,
    );
  }

  /// Replaces the current rest duration with [seconds] clamped to `30..600`.
  Future<void> setDuration(int seconds) async {
    final clamped = seconds.clamp(
      AppSettings.minRestSeconds,
      AppSettings.maxRestSeconds,
    );

    if (!state.isActive) {
      await start(
        clamped,
        exerciseId: state.exerciseId,
        alertMode: _alertMode,
        vibrate: _vibrate,
      );
      return;
    }

    if (state.isPaused) {
      state = state.copyWith(
        remainingSeconds: clamped,
        totalSeconds: clamped,
        clearEndTimeUtc: true,
        justFinished: false,
      );
      return;
    }

    final now = _clock().toUtc();
    final newEnd = now.add(Duration(seconds: clamped));
    state = state.copyWith(
      remainingSeconds: clamped,
      totalSeconds: clamped,
      endTimeUtc: newEnd,
      justFinished: false,
    );
    await _audioBridge.updateRestTimer(
      endTimeUtc: newEnd,
      alertMode: _alertMode,
      vibrate: _vibrate,
    );
  }

  /// Pauses a running countdown or resumes a paused countdown.
  Future<void> togglePause() async {
    if (state.isRunning && state.endTimeUtc != null) {
      final now = _clock().toUtc();
      final remaining = _remainingSecondsFrom(state.endTimeUtc!, now);
      if (remaining <= 0) {
        await _complete(playForegroundCue: false);
        return;
      }

      _stopTicker();
      state = state.copyWith(
        isRunning: false,
        isPaused: true,
        remainingSeconds: remaining,
        clearEndTimeUtc: true,
        justFinished: false,
      );
      await _audioBridge.cancelRestTimer();
      return;
    }

    if (state.isPaused) {
      if (state.remainingSeconds <= 0) {
        await _complete(playForegroundCue: false);
        return;
      }

      final now = _clock().toUtc();
      final newEnd = now.add(Duration(seconds: state.remainingSeconds));
      _startTicker();
      state = state.copyWith(
        isRunning: true,
        isPaused: false,
        endTimeUtc: newEnd,
        justFinished: false,
      );
      await _audioBridge.startRestTimer(
        endTimeUtc: newEnd,
        alertMode: _alertMode,
        vibrate: _vibrate,
      );
    }
  }

  /// Cancels any active or paused rest countdown and resets to idle.
  Future<void> skip() async {
    _stopTicker();
    final hadTimer = state.isActive || state.justFinished;
    state = const RestTimerState.idle();
    if (hadTimer) {
      await _audioBridge.cancelRestTimer();
    }
  }

  /// Recomputes remaining seconds from wall clock and completes once at `<= 0`.
  Future<void> syncNow() async {
    if (!state.isRunning || state.endTimeUtc == null) return;

    final now = _clock().toUtc();
    final remaining = _remainingSecondsFrom(state.endTimeUtc!, now);
    if (remaining <= 0) {
      await _complete(playForegroundCue: false);
      return;
    }

    if (remaining != state.remainingSeconds) {
      state = state.copyWith(remainingSeconds: remaining);
    }
  }

  /// Clears [RestTimerState.justFinished] after the UI handles completion.
  void acknowledgeFinished() {
    if (!state.justFinished) return;
    if (!state.isActive) {
      state = const RestTimerState.idle();
    } else {
      state = state.copyWith(justFinished: false);
    }
  }

  /// Completes the countdown once.
  ///
  /// Natural expiration sets [playForegroundCue] to `false` because Android's
  /// `RestTimerForegroundService` owns cue playback at `endTimeUtc` (and
  /// `cancelRestTimer` guards tight boundary ticks). Early manual completion via
  /// `adjustSeconds(-30)` cancels the service before `endTimeUtc` and triggers
  /// `playPreviewCue` once.
  Future<void> _complete({required bool playForegroundCue}) async {
    _stopTicker();
    state = RestTimerState(
      isRunning: false,
      isPaused: false,
      remainingSeconds: 0,
      totalSeconds: state.totalSeconds,
      exerciseId: state.exerciseId,
      endTimeUtc: null,
      justFinished: true,
    );
    await _audioBridge.cancelRestTimer();
    if (playForegroundCue) {
      await _audioBridge.playPreviewCue(
        alertMode: _alertMode,
        vibrate: _vibrate,
      );
    }
  }

  int _remainingSecondsFrom(DateTime endTimeUtc, DateTime now) {
    final diffMs = endTimeUtc.difference(now).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs + 999) ~/ 1000;
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(_tickInterval, (_) {
      unawaited(syncNow());
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }
}

final restTimerProvider = NotifierProvider<RestTimerController, RestTimerState>(
  RestTimerController.new,
);
