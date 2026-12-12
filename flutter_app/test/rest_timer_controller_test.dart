import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/audio/rest_audio_service.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/features/workout/application/rest_timer_controller.dart';

class _RecordedCall {
  const _RecordedCall(
    this.method, {
    this.endTimeUtc,
    this.alertMode,
    this.vibrate,
  });

  final String method;
  final DateTime? endTimeUtc;
  final RestAlertMode? alertMode;
  final bool? vibrate;
}

class _FakeRestAudioBridge implements RestAudioBridge {
  final List<_RecordedCall> calls = [];
  bool startResult = true;
  bool updateResult = true;
  bool cancelResult = true;
  bool previewResult = true;
  bool headsetConnectedResult = true;

  @override
  Future<bool> startRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async {
    calls.add(
      _RecordedCall(
        'startRestTimer',
        endTimeUtc: endTimeUtc,
        alertMode: alertMode,
        vibrate: vibrate,
      ),
    );
    return startResult;
  }

  @override
  Future<bool> updateRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async {
    calls.add(
      _RecordedCall(
        'updateRestTimer',
        endTimeUtc: endTimeUtc,
        alertMode: alertMode,
        vibrate: vibrate,
      ),
    );
    return updateResult;
  }

  @override
  Future<bool> cancelRestTimer() async {
    calls.add(const _RecordedCall('cancelRestTimer'));
    return cancelResult;
  }

  @override
  Future<bool> playPreviewCue({
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async {
    calls.add(
      _RecordedCall(
        'playPreviewCue',
        alertMode: alertMode,
        vibrate: vibrate,
      ),
    );
    return previewResult;
  }

  @override
  Future<bool> isHeadsetConnected() async {
    calls.add(const _RecordedCall('isHeadsetConnected'));
    return headsetConnectedResult;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer createContainer({
    required DateTime Function() clock,
    required _FakeRestAudioBridge bridge,
  }) {
    final container = ProviderContainer(
      overrides: [
        clockNowProvider.overrideWithValue(clock),
        restAudioBridgeProvider.overrideWithValue(bridge),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test(
    'start initializes remainingSeconds and calls audio bridge startRestTimer',
    () async {
      final now = DateTime.utc(2026, 12, 12, 10, 0, 0);
      final bridge = _FakeRestAudioBridge();
      final container = createContainer(clock: () => now, bridge: bridge);

      final controller = container.read(restTimerProvider.notifier);
      await controller.start(
        90,
        exerciseId: 'bench-press',
        alertMode: RestAlertMode.headphoneOnly,
        vibrate: true,
      );

      final state = container.read(restTimerProvider);
      expect(state.isRunning, isTrue);
      expect(state.isPaused, isFalse);
      expect(state.remainingSeconds, 90);
      expect(state.totalSeconds, 90);
      expect(state.exerciseId, 'bench-press');
      expect(state.endTimeUtc, DateTime.utc(2026, 12, 12, 10, 1, 30));
      expect(state.justFinished, isFalse);
      expect(state.progress, 1.0);

      expect(bridge.calls, hasLength(1));
      expect(bridge.calls.single.method, 'startRestTimer');
      expect(
        bridge.calls.single.endTimeUtc,
        DateTime.utc(2026, 12, 12, 10, 1, 30),
      );
      expect(bridge.calls.single.alertMode, RestAlertMode.headphoneOnly);
      expect(bridge.calls.single.vibrate, isTrue);
    },
  );

  test('adjustSeconds(+30) adds 30s and caps at 600s', () async {
    final now = DateTime.utc(2026, 12, 12, 10, 0, 0);
    final bridge = _FakeRestAudioBridge();
    final container = createContainer(clock: () => now, bridge: bridge);

    final controller = container.read(restTimerProvider.notifier);
    await controller.start(580, exerciseId: 'squat');
    await controller.adjustSeconds(30);

    final state = container.read(restTimerProvider);
    expect(state.isRunning, isTrue);
    expect(state.remainingSeconds, 600);
    expect(state.totalSeconds, 600);
    expect(state.endTimeUtc, DateTime.utc(2026, 12, 12, 10, 10, 0));

    // A second +30s stays capped at 600s.
    await controller.adjustSeconds(30);
    final cappedAgain = container.read(restTimerProvider);
    expect(cappedAgain.remainingSeconds, 600);
    expect(cappedAgain.endTimeUtc, DateTime.utc(2026, 12, 12, 10, 10, 0));
    expect(
      bridge.calls.where((call) => call.method == 'updateRestTimer'),
      hasLength(2),
    );
  });

  test(
    'adjustSeconds(-30) subtracts 30s and finishes immediately without negative seconds when remaining <= 30',
    () async {
      final now = DateTime.utc(2026, 12, 12, 10, 0, 0);
      final bridge = _FakeRestAudioBridge();
      final container = createContainer(clock: () => now, bridge: bridge);

      final controller = container.read(restTimerProvider.notifier);
      await controller.start(
        50,
        exerciseId: 'deadlift',
        alertMode: RestAlertMode.mediaAuto,
        vibrate: false,
      );

      await controller.adjustSeconds(-30);
      final afterFirst = container.read(restTimerProvider);
      expect(afterFirst.isRunning, isTrue);
      expect(afterFirst.remainingSeconds, 20);
      expect(afterFirst.justFinished, isFalse);

      // Remaining <= 30: subtracting 30 finishes immediately without negative values.
      await controller.adjustSeconds(-30);
      final finished = container.read(restTimerProvider);
      expect(finished.isRunning, isFalse);
      expect(finished.isPaused, isFalse);
      expect(finished.remainingSeconds, 0);
      expect(finished.endTimeUtc, isNull);
      expect(finished.justFinished, isTrue);
      expect(finished.progress, 0.0);

      expect(
        bridge.calls.map((c) => c.method).toList(),
        ['startRestTimer', 'updateRestTimer', 'cancelRestTimer', 'playPreviewCue'],
      );
      expect(bridge.calls.last.alertMode, RestAlertMode.mediaAuto);
      expect(bridge.calls.last.vibrate, isFalse);

      controller.acknowledgeFinished();
      expect(container.read(restTimerProvider).justFinished, isFalse);
    },
  );

  test(
    'wall-clock jump past endTimeUtc finishes timer exactly once and cancels service',
    () async {
      var now = DateTime.utc(2026, 12, 12, 10, 0, 0);
      final bridge = _FakeRestAudioBridge();
      final container = createContainer(clock: () => now, bridge: bridge);

      final controller = container.read(restTimerProvider.notifier);
      await controller.start(90, exerciseId: 'overhead-press');

      // Halfway check updates remaining and progress from wall-clock.
      now = now.add(const Duration(seconds: 45));
      await controller.syncNow();
      final mid = container.read(restTimerProvider);
      expect(mid.isRunning, isTrue);
      expect(mid.remainingSeconds, 45);
      expect(mid.progress, closeTo(0.5, 1e-9));

      // Jump past endTimeUtc.
      now = now.add(const Duration(seconds: 120));
      await controller.syncNow();
      final finished = container.read(restTimerProvider);
      expect(finished.isRunning, isFalse);
      expect(finished.isPaused, isFalse);
      expect(finished.remainingSeconds, 0);
      expect(finished.endTimeUtc, isNull);
      expect(finished.justFinished, isTrue);

      // Subsequent syncNow calls must not re-fire completion or cancel again.
      await controller.syncNow();
      await controller.syncNow();
      expect(
        bridge.calls.where((call) => call.method == 'cancelRestTimer'),
        hasLength(1),
      );
      expect(
        bridge.calls.where((call) => call.method == 'playPreviewCue'),
        isEmpty,
      );
    },
  );

  test(
    'MethodChannelRestAudioService catches MissingPluginException and returns false',
    () async {
      const channel = MethodChannel('ironlog/audio');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, null);

      const service = MethodChannelRestAudioService();
      final end = DateTime.utc(2026, 12, 12, 10, 1, 30);

      expect(
        await service.startRestTimer(
          endTimeUtc: end,
          alertMode: RestAlertMode.headphoneOnly,
          vibrate: true,
        ),
        isFalse,
      );
      expect(
        await service.updateRestTimer(
          endTimeUtc: end,
          alertMode: RestAlertMode.headphoneOnly,
          vibrate: true,
        ),
        isFalse,
      );
      expect(await service.cancelRestTimer(), isFalse);
      expect(
        await service.playPreviewCue(
          alertMode: RestAlertMode.headphoneOnly,
          vibrate: true,
        ),
        isFalse,
      );
      expect(await service.isHeadsetConnected(), isFalse);
    },
  );

  test(
    'MethodChannelRestAudioService handles PlatformException and forwards payloads',
    () async {
      const channel = MethodChannel('ironlog/audio');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final captured = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        captured.add(call);
        if (call.method == 'cancelRestTimer') {
          throw PlatformException(code: 'AUDIO_ERR', message: 'failed');
        }
        return true;
      });

      const service = MethodChannelRestAudioService();
      final end = DateTime.utc(2026, 12, 12, 10, 1, 30);

      expect(
        await service.startRestTimer(
          endTimeUtc: end,
          alertMode: RestAlertMode.vibrateOnly,
          vibrate: true,
        ),
        isTrue,
      );
      expect(
        await service.updateRestTimer(
          endTimeUtc: end.add(const Duration(seconds: 30)),
          alertMode: RestAlertMode.silent,
          vibrate: false,
        ),
        isTrue,
      );
      expect(await service.cancelRestTimer(), isFalse);
      expect(
        await service.playPreviewCue(
          alertMode: RestAlertMode.headphoneOnly,
          vibrate: true,
        ),
        isTrue,
      );
      expect(await service.isHeadsetConnected(), isTrue);

      expect(captured.map((c) => c.method).toList(), [
        'startRestTimer',
        'updateRestTimer',
        'cancelRestTimer',
        'playPreviewCue',
        'isHeadsetConnected',
      ]);
      expect(captured[0].arguments, {
        'endTimeEpochMs': end.millisecondsSinceEpoch,
        'alertMode': 'vibrateOnly',
        'vibrate': true,
      });
      expect(captured[1].arguments, {
        'endTimeEpochMs':
            end.add(const Duration(seconds: 30)).millisecondsSinceEpoch,
        'alertMode': 'silent',
        'vibrate': false,
      });
      expect(captured[3].arguments, {
        'alertMode': 'headphoneOnly',
        'vibrate': true,
      });
    },
  );

  test(
    'togglePause, skip, setDuration, and alertMode forwarding work cleanly',
    () async {
      var now = DateTime.utc(2026, 12, 12, 10, 0, 0);
      final bridge = _FakeRestAudioBridge();
      final container = createContainer(clock: () => now, bridge: bridge);
      final controller = container.read(restTimerProvider.notifier);

      // Start with vibrateOnly mode.
      await controller.start(
        90,
        exerciseId: 'row',
        alertMode: RestAlertMode.vibrateOnly,
        vibrate: true,
      );
      expect(bridge.calls.last.alertMode, RestAlertMode.vibrateOnly);

      // Advance 25s and pause.
      now = now.add(const Duration(seconds: 25));
      await controller.togglePause();
      final paused = container.read(restTimerProvider);
      expect(paused.isRunning, isFalse);
      expect(paused.isPaused, isTrue);
      expect(paused.remainingSeconds, 65);
      expect(paused.endTimeUtc, isNull);
      expect(bridge.calls.last.method, 'cancelRestTimer');

      // Advance wall clock while paused — remaining stays frozen at 65s.
      now = now.add(const Duration(seconds: 500));
      await controller.syncNow();
      expect(container.read(restTimerProvider).remainingSeconds, 65);

      // Resume preserves remainingSeconds and forwards prior alertMode/vibrate.
      await controller.togglePause();
      final resumed = container.read(restTimerProvider);
      expect(resumed.isRunning, isTrue);
      expect(resumed.isPaused, isFalse);
      expect(resumed.remainingSeconds, 65);
      expect(resumed.endTimeUtc, now.add(const Duration(seconds: 65)));
      expect(bridge.calls.last.method, 'startRestTimer');
      expect(bridge.calls.last.alertMode, RestAlertMode.vibrateOnly);
      expect(bridge.calls.last.vibrate, isTrue);

      // setDuration clamps to 30..600 and updates active timer.
      await controller.setDuration(10);
      expect(container.read(restTimerProvider).remainingSeconds, 30);
      expect(container.read(restTimerProvider).totalSeconds, 30);
      expect(bridge.calls.last.method, 'updateRestTimer');

      await controller.setDuration(900);
      expect(container.read(restTimerProvider).remainingSeconds, 600);
      expect(container.read(restTimerProvider).totalSeconds, 600);

      // Skip resets to idle and cancels service.
      await controller.skip();
      final skipped = container.read(restTimerProvider);
      expect(skipped, const RestTimerState.idle());
      expect(bridge.calls.last.method, 'cancelRestTimer');

      // Forward silent alert mode on new start.
      await controller.start(
        60,
        alertMode: RestAlertMode.silent,
        vibrate: false,
      );
      expect(bridge.calls.last.method, 'startRestTimer');
      expect(bridge.calls.last.alertMode, RestAlertMode.silent);
      expect(bridge.calls.last.vibrate, isFalse);
    },
  );
}
