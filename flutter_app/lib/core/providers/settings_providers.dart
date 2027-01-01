import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/domain_enums.dart';
import '../settings/app_settings.dart';
import '../settings/settings_store.dart';
import 'repository_providers.dart';

final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => ref.watch(fitnessRepositoriesProvider).settings,
);

final appSettingsProvider =
    AsyncNotifierProvider<AppSettingsNotifier, AppSettings>(
      AppSettingsNotifier.new,
    );

class AppSettingsNotifier extends AsyncNotifier<AppSettings> {
  late SettingsStore _store;

  @override
  Future<AppSettings> build() async {
    _store = ref.watch(settingsStoreProvider);
    try {
      return await _store.read();
    } on Object {
      return AppSettings.defaults;
    }
  }

  Future<bool> setWeightUnit(AppSettings current, String unit) async {
    final parsed = WeightUnit.values.firstWhere(
      (value) => value.name == unit,
      orElse: () => current.weightUnit,
    );
    return _save(current.copyWith(weightUnit: parsed));
  }

  Future<bool> setReminderEnabled(AppSettings current, bool enabled) async =>
      _save(current.copyWith(remindersEnabled: enabled));

  Future<bool> setThemeMode(AppSettings current, String mode) async =>
      _save(current.copyWith(themeMode: mode));

  Future<bool> setBodyArtSex(AppSettings current, String sex) async =>
      _save(current.copyWith(bodyArtSex: sex));

  Future<bool> setHeatmapTone(AppSettings current, String tone) async =>
      _save(current.copyWith(heatmapTone: tone));

  Future<bool> setRecoverySpeed(AppSettings current, int speed) async =>
      _save(current.copyWith(recoverySpeed: speed.clamp(0, 2)));

  Future<bool> setDefaultTemplate(AppSettings current, String? id) async =>
      _save(
        id == null
            ? current.copyWith(clearDefaultTemplate: true)
            : current.copyWith(defaultTemplateId: id),
      );

  Future<bool> setTemplateOrder(
    AppSettings current,
    List<String> order,
  ) async =>
      _save(current.copyWith(templateOrder: List<String>.unmodifiable(order)));

  Future<bool> setDefaultRestSeconds(AppSettings current, int seconds) async =>
      _save(
        current.copyWith(
          defaultRestSeconds: seconds.clamp(
            AppSettings.minRestSeconds,
            AppSettings.maxRestSeconds,
          ),
        ),
      );

  Future<bool> setWarmupRestSeconds(AppSettings current, int seconds) async =>
      _save(
        current.copyWith(
          warmupRestSeconds: seconds.clamp(
            AppSettings.minRestSeconds,
            AppSettings.maxRestSeconds,
          ),
        ),
      );

  Future<bool> setRestAlertMode(
    AppSettings current,
    RestAlertMode mode,
  ) async => _save(current.copyWith(restAlertMode: mode));

  Future<bool> setRestVibrationEnabled(
    AppSettings current,
    bool enabled,
  ) async => _save(current.copyWith(restVibrationEnabled: enabled));

  Future<bool> togglePinnedExercise(
    AppSettings current,
    String exerciseId,
  ) async {
    final trimmed = exerciseId.trim();
    if (trimmed.isEmpty) return true;
    final next = List<String>.from(current.pinnedExerciseIds);
    if (next.contains(trimmed)) {
      next.remove(trimmed);
    } else {
      next.add(trimmed);
    }
    return _save(
      current.copyWith(pinnedExerciseIds: List<String>.unmodifiable(next)),
    );
  }

  Future<bool> setExerciseRestSeconds(
    AppSettings current,
    String exerciseId,
    int? seconds,
  ) async {
    final trimmed = exerciseId.trim();
    if (trimmed.isEmpty) return true;
    final next = Map<String, int>.from(current.exerciseRestSeconds);
    if (seconds == null) {
      next.remove(trimmed);
    } else {
      next[trimmed] = seconds.clamp(
        AppSettings.minRestSeconds,
        AppSettings.maxRestSeconds,
      );
    }
    return _save(
      current.copyWith(
        exerciseRestSeconds: next.isEmpty
            ? const <String, int>{}
            : Map<String, int>.unmodifiable(next),
      ),
    );
  }

  Future<bool> setExerciseWeightMode(
    AppSettings current,
    String exerciseId,
    String mode,
  ) async {
    final trimmed = exerciseId.trim();
    if (trimmed.isEmpty) return true;
    final normalized = mode == 'perSide' ? 'perSide' : 'total';
    final next = Map<String, String>.from(current.exerciseWeightModes);
    if (normalized == 'total') {
      next.remove(trimmed);
    } else {
      next[trimmed] = normalized;
    }
    return _save(
      current.copyWith(
        exerciseWeightModes: next.isEmpty
            ? const <String, String>{}
            : Map<String, String>.unmodifiable(next),
      ),
    );
  }

  Future<bool> setBackgroundPermissionPromptDismissedForever(
    AppSettings current,
    bool dismissed,
  ) => _save(
    current.copyWith(backgroundPermissionPromptDismissedForever: dismissed),
  );

  Future<bool> markInitialPermissionPromptShown(
    AppSettings current, {
    bool dismissForever = false,
  }) => _save(
    current.copyWith(
      hasCompletedInitialPermissionPrompt: true,
      backgroundPermissionPromptDismissedForever: dismissForever
          ? true
          : current.backgroundPermissionPromptDismissedForever,
    ),
  );

  Future<bool> restore(AppSettings settings) => _save(settings);

  Future<bool> _save(AppSettings next) async {
    try {
      await _store.write(next);
      state = AsyncData(next);
      return true;
    } on Object {
      // Keep the in-memory state usable even if a platform store is read-only.
      state = AsyncData(next);
      return false;
    }
  }
}
