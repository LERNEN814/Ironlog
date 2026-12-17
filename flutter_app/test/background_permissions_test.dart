// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/app.dart';
import 'package:ironlog/core/audio/rest_audio_service.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/permissions/background_permission_service.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/settings/app_settings.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/settings/settings_page.dart';
import 'package:ironlog/features/shell/app_shell_page.dart';

class _FakeBackgroundPermissionBridge implements BackgroundPermissionBridge {
  _FakeBackgroundPermissionBridge(this.status);

  BackgroundPermissionStatus status;
  final List<String> calls = <String>[];

  @override
  Future<BackgroundPermissionStatus> getPermissionStatus() async => status;

  @override
  Future<bool> requestNotificationPermission({
    bool openSettingsFallback = true,
  }) async {
    calls.add('requestNotificationPermission');
    return true;
  }

  @override
  Future<bool> openNotificationSettings() async {
    calls.add('openNotificationSettings');
    return true;
  }

  @override
  Future<bool> openExactAlarmSettings() async {
    calls.add('openExactAlarmSettings');
    return true;
  }

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async {
    calls.add('requestIgnoreBatteryOptimizations');
    return true;
  }

  @override
  Future<bool> openAppDetailsSettings() async {
    calls.add('openAppDetailsSettings');
    return true;
  }
}

class _StubRestAudioBridge implements RestAudioBridge {
  @override
  Future<bool> cancelRestTimer() async => true;

  @override
  Future<bool> isHeadsetConnected() async => true;

  @override
  Future<bool> playPreviewCue({
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => true;

  @override
  Future<bool> startRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => true;

  @override
  Future<bool> updateRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => true;
}

void main() {
  test('AppSettings serializes and defaults background permission flags', () {
    final defaults = AppSettings.fromJson(const {'weightUnit': 'kg'});
    expect(defaults.hasCompletedInitialPermissionPrompt, isFalse);
    expect(defaults.backgroundPermissionPromptDismissedForever, isFalse);

    const configured = AppSettings(
      hasCompletedInitialPermissionPrompt: true,
      backgroundPermissionPromptDismissedForever: true,
    );
    final decoded = AppSettings.fromJson(configured.toJson());
    expect(decoded.hasCompletedInitialPermissionPrompt, isTrue);
    expect(decoded.backgroundPermissionPromptDismissedForever, isTrue);
    expect(decoded, configured);
  });

  testWidgets(
    'AppShellPage shows first-launch permission prompt, closes cleanly, and respects never-show-again',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final bridge = _FakeBackgroundPermissionBridge(
        const BackgroundPermissionStatus(
          supported: true,
          notificationsGranted: true,
          exactAlarmGranted: false,
          batteryOptimizationIgnored: false,
          isSamsung: true,
          sdkInt: 36,
        ),
      );

      // 1) First launch: missing permissions -> initial prompt, tap 关闭
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(_StubRestAudioBridge()),
            backgroundPermissionBridgeProvider.overrideWithValue(bridge),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('background-permission-dialog')), findsOneWidget);
      expect(find.text('开启后台保活与息屏提醒权限'), findsOneWidget);
      expect(find.textContaining('One UI 提示'), findsOneWidget);

      await tester.tap(find.byKey(const Key('perm-dialog-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('background-permission-dialog')), findsNothing);

      final afterClose = await repositories.settings.read();
      expect(afterClose.hasCompletedInitialPermissionPrompt, isTrue);
      expect(afterClose.backgroundPermissionPromptDismissedForever, isFalse);

      // 2) Second launch: self-check dialog appears; tap 不再显示
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(_StubRestAudioBridge()),
            backgroundPermissionBridgeProvider.overrideWithValue(bridge),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('后台保活权限自检'), findsOneWidget);
      await tester.tap(find.byKey(const Key('perm-dialog-never')));
      await tester.pumpAndSettle();

      final afterNever = await repositories.settings.read();
      expect(afterNever.backgroundPermissionPromptDismissedForever, isTrue);

      // 3) Third launch: dismissed forever -> no dialog
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(_StubRestAudioBridge()),
            backgroundPermissionBridgeProvider.overrideWithValue(bridge),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('background-permission-dialog')), findsNothing);
    },
  );

  testWidgets(
    'AppShellPage skips dialog when all permissions granted and SettingsPage manages permissions & One UI hints',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      await repositories.settings.write(
        const AppSettings(
          hasCompletedInitialPermissionPrompt: true,
          backgroundPermissionPromptDismissedForever: true,
        ),
      );

      final grantedBridge = _FakeBackgroundPermissionBridge(
        const BackgroundPermissionStatus(
          supported: true,
          notificationsGranted: true,
          exactAlarmGranted: true,
          batteryOptimizationIgnored: true,
          isSamsung: true,
          sdkInt: 36,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(_StubRestAudioBridge()),
            backgroundPermissionBridgeProvider.overrideWithValue(grantedBridge),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('background-permission-dialog')), findsNothing);

      // Navigate directly from missing-permission dialog into SettingsPage
      final missingBridge = _FakeBackgroundPermissionBridge(
        const BackgroundPermissionStatus(
          supported: true,
          notificationsGranted: false,
          exactAlarmGranted: false,
          batteryOptimizationIgnored: false,
          isSamsung: true,
          sdkInt: 36,
        ),
      );
      await repositories.settings.write(const AppSettings());
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(_StubRestAudioBridge()),
            backgroundPermissionBridgeProvider.overrideWithValue(missingBridge),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('perm-dialog-open-settings')));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsPage), findsOneWidget);
      expect(
        find.byKey(const Key('settings-background-permissions-card')),
        findsOneWidget,
      );
      expect(find.text('缺少 3 项权限，可能导致黑屏不响或倒计时停滞'), findsOneWidget);
      expect(find.text('三星 One UI 保活建议'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('perm-tile-notifications')),
      );
      await tester.tap(find.byKey(const Key('perm-tile-notifications')));
      await tester.ensureVisible(
        find.byKey(const Key('perm-tile-exact-alarm')),
      );
      await tester.tap(find.byKey(const Key('perm-tile-exact-alarm')));
      await tester.ensureVisible(find.byKey(const Key('perm-tile-battery')));
      await tester.tap(find.byKey(const Key('perm-tile-battery')));
      await tester.ensureVisible(
        find.byKey(const Key('perm-samsung-app-details')),
      );
      await tester.tap(find.byKey(const Key('perm-samsung-app-details')));
      await tester.ensureVisible(
        find.byKey(const Key('perm-startup-selfcheck-switch')),
      );
      await tester.tap(find.byKey(const Key('perm-startup-selfcheck-switch')));
      await tester.pumpAndSettle();

      expect(missingBridge.calls, [
        'requestNotificationPermission',
        'openExactAlarmSettings',
        'requestIgnoreBatteryOptimizations',
        'openAppDetailsSettings',
      ]);
      final updatedSettings = await repositories.settings.read();
      expect(updatedSettings.backgroundPermissionPromptDismissedForever, isTrue);
    },
  );
}
