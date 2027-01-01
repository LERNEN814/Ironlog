import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/providers/settings_providers.dart';
import 'package:ironlog/core/settings/app_settings.dart';
import 'package:ironlog/core/settings/settings_store.dart';

void main() {
  test('settings JSON round trip preserves template order', () {
    const settings = AppSettings(templateOrder: ['squat', 'bench']);

    expect(AppSettings.fromJson(settings.toJson()), settings);
  });

  test('in-memory settings round trip preserves preferences', () async {
    final store = InMemorySettingsStore();
    const settings = AppSettings(
      weightUnit: WeightUnit.lb,
      remindersEnabled: true,
      defaultTemplateId: 'push-day',
      templateOrder: ['pull-day', 'push-day'],
      themeMode: 'system',
    );

    await store.write(settings);

    expect(await store.read(), settings);
  });

  test(
    'SharedPreferences settings round trip and malformed fallback',
    () async {
      SharedPreferences.setMockInitialValues({
        'ironlog.settings.v1': '{bad json',
      });
      final preferences = await SharedPreferences.getInstance();
      final store = SharedPreferencesSettingsStore(preferences);

      expect(await store.read(), AppSettings.defaults);

      const settings = AppSettings(
        weightUnit: WeightUnit.lb,
        remindersEnabled: true,
        defaultTemplateId: 'pull-day',
        templateOrder: ['pull-day', 'legs-day'],
      );
      await store.write(settings);
      expect(await store.read(), settings);
    },
  );

  test('Hive settings survive closing and reopening the box', () async {
    final directory = await Directory.systemTemp.createTemp(
      'fitness-settings-',
    );
    addTearDown(() async {
      await Hive.close();
      await directory.delete(recursive: true);
    });

    Hive.init(directory.path);
    final box = await Hive.openBox<dynamic>('settings-test');
    final store = HiveSettingsStore(box);
    const settings = AppSettings(
      weightUnit: WeightUnit.lb,
      remindersEnabled: true,
      templateOrder: ['legs-day', 'push-day'],
      themeMode: 'light',
    );
    await store.write(settings);
    expect(await store.read(), settings);
    await Hive.close();

    final reopened = HiveSettingsStore(
      await Hive.openBox<dynamic>('settings-test'),
    );
    expect(await reopened.read(), settings);
  });

  test('AppSettings preserves explicit dark theme from v1 JSON while missing themeMode defaults to system', () {
    final legacyDark = AppSettings.fromJson({
      'weightUnit': 'lb',
      'remindersEnabled': true,
      'themeMode': 'dark',
    });
    expect(legacyDark.themeMode, 'dark');
    expect(legacyDark.weightUnit, WeightUnit.lb);
    expect(legacyDark.remindersEnabled, isTrue);
    expect(legacyDark.defaultRestSeconds, 90);
    expect(legacyDark.restAlertMode, RestAlertMode.headphoneOnly);
    expect(legacyDark.restVibrationEnabled, isTrue);
    expect(legacyDark.pinnedExerciseIds, isEmpty);
    expect(legacyDark.exerciseRestSeconds, isEmpty);

    final missingTheme = AppSettings.fromJson({'weightUnit': 'kg'});
    expect(missingTheme.themeMode, 'system');
    expect(AppSettings.defaults.themeMode, 'system');
  });

  test('AppSettings round-trips restAlertMode, pinnedExerciseIds, and exerciseRestSeconds and handles corrupt store safely', () async {
    const configured = AppSettings(
      themeMode: 'light',
      defaultRestSeconds: 120,
      warmupRestSeconds: 60,
      restAlertMode: RestAlertMode.mediaAuto,
      restVibrationEnabled: false,
      pinnedExerciseIds: ['bench-press', 'barbell-squat'],
      exerciseRestSeconds: {'bench-press': 150, 'barbell-squat': 180},
    );
    final roundTripped = AppSettings.fromJson(configured.toJson());
    expect(roundTripped, configured);
    expect(roundTripped.hashCode, configured.hashCode);

    // Missing warmupRestSeconds defaults to 90s for legacy settings JSON
    expect(
      AppSettings.fromJson(const {'weightUnit': 'kg'}).warmupRestSeconds,
      90,
    );

    // Clamps defaultRestSeconds & warmupRestSeconds into 30..600
    final clamped = AppSettings.fromJson({
      'defaultRestSeconds': 10,
      'warmupRestSeconds': 999,
      'exerciseRestSeconds': {'bench-press': 999},
    });
    expect(clamped.defaultRestSeconds, 30);
    expect(clamped.warmupRestSeconds, 600);
    expect(clamped.exerciseRestSeconds['bench-press'], 600);

    // Corrupt store falls back cleanly to AppSettings.defaults
    SharedPreferences.setMockInitialValues({
      'ironlog.settings.v1': 'not-valid-json',
    });
    final preferences = await SharedPreferences.getInstance();
    final corruptStore = SharedPreferencesSettingsStore(preferences);
    expect(await corruptStore.read(), AppSettings.defaults);
  });

  test(
    'AppSettingsNotifier updates v2 rest and pinned exercise preferences',
    () async {
      final store = InMemorySettingsStore();
      final container = ProviderContainer(
        overrides: [settingsStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      var current = await container.read(appSettingsProvider.future);
      final notifier = container.read(appSettingsProvider.notifier);

      await notifier.setDefaultRestSeconds(current, 750);
      current = container.read(appSettingsProvider).requireValue;
      expect(current.defaultRestSeconds, 600);

      await notifier.setWarmupRestSeconds(current, 120);
      current = container.read(appSettingsProvider).requireValue;
      expect(current.warmupRestSeconds, 120);

      await notifier.setRestAlertMode(current, RestAlertMode.vibrateOnly);
      current = container.read(appSettingsProvider).requireValue;
      expect(current.restAlertMode, RestAlertMode.vibrateOnly);

      await notifier.setRestVibrationEnabled(current, false);
      current = container.read(appSettingsProvider).requireValue;
      expect(current.restVibrationEnabled, isFalse);

      await notifier.togglePinnedExercise(current, 'bench-press');
      current = container.read(appSettingsProvider).requireValue;
      expect(current.pinnedExerciseIds, ['bench-press']);

      await notifier.togglePinnedExercise(current, 'bench-press');
      current = container.read(appSettingsProvider).requireValue;
      expect(current.pinnedExerciseIds, isEmpty);

      await notifier.setExerciseRestSeconds(current, 'bench-press', 180);
      current = container.read(appSettingsProvider).requireValue;
      expect(current.exerciseRestSeconds, {'bench-press': 180});

      await notifier.setExerciseRestSeconds(current, 'bench-press', null);
      current = container.read(appSettingsProvider).requireValue;
      expect(current.exerciseRestSeconds, isEmpty);
    },
  );
}
