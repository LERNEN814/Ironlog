import '../models/domain_enums.dart';

/// Small, version-tolerant preferences used by the settings screen.
///
/// Settings are intentionally separate from workout data. A failed settings
/// plugin must never prevent the local workout repositories from opening.
class AppSettings {
  const AppSettings({
    this.weightUnit = WeightUnit.kg,
    this.remindersEnabled = false,
    this.defaultTemplateId,
    this.templateOrder = const <String>[],
    this.themeMode = 'system',
    this.defaultRestSeconds = defaultRestDurationSeconds,
    this.warmupRestSeconds = defaultWarmupRestDurationSeconds,
    this.restAlertMode = RestAlertMode.headphoneOnly,
    this.restVibrationEnabled = true,
    this.pinnedExerciseIds = const <String>[],
    this.exerciseRestSeconds = const <String, int>{},
    this.exerciseWeightModes = const <String, String>{},
    this.bodyArtSex = 'male',
    this.heatmapTone = 'ember',
    this.recoverySpeed = 1,
    this.hasCompletedInitialPermissionPrompt = false,
    this.backgroundPermissionPromptDismissedForever = false,
  });

  static const int minRestSeconds = 30;
  static const int maxRestSeconds = 600;
  static const int defaultRestDurationSeconds = 90;
  static const int defaultWarmupRestDurationSeconds = 90;

  final WeightUnit weightUnit;
  final bool remindersEnabled;
  final String? defaultTemplateId;
  final List<String> templateOrder;
  final String themeMode;
  final int defaultRestSeconds;
  final int warmupRestSeconds;
  final RestAlertMode restAlertMode;
  final bool restVibrationEnabled;
  final List<String> pinnedExerciseIds;
  final Map<String, int> exerciseRestSeconds;
  final Map<String, String> exerciseWeightModes;
  final String bodyArtSex;
  final String heatmapTone;
  final int recoverySpeed;
  final bool hasCompletedInitialPermissionPrompt;
  final bool backgroundPermissionPromptDismissedForever;

  static const defaults = AppSettings();

  AppSettings copyWith({
    WeightUnit? weightUnit,
    bool? remindersEnabled,
    String? defaultTemplateId,
    bool clearDefaultTemplate = false,
    List<String>? templateOrder,
    String? themeMode,
    int? defaultRestSeconds,
    int? warmupRestSeconds,
    RestAlertMode? restAlertMode,
    bool? restVibrationEnabled,
    List<String>? pinnedExerciseIds,
    Map<String, int>? exerciseRestSeconds,
    Map<String, String>? exerciseWeightModes,
    String? bodyArtSex,
    String? heatmapTone,
    int? recoverySpeed,
    bool? hasCompletedInitialPermissionPrompt,
    bool? backgroundPermissionPromptDismissedForever,
  }) => AppSettings(
    weightUnit: weightUnit ?? this.weightUnit,
    remindersEnabled: remindersEnabled ?? this.remindersEnabled,
    defaultTemplateId: clearDefaultTemplate
        ? null
        : (defaultTemplateId ?? this.defaultTemplateId),
    templateOrder: templateOrder ?? this.templateOrder,
    themeMode: themeMode ?? this.themeMode,
    defaultRestSeconds: defaultRestSeconds != null
        ? defaultRestSeconds.clamp(minRestSeconds, maxRestSeconds)
        : this.defaultRestSeconds,
    warmupRestSeconds: warmupRestSeconds != null
        ? warmupRestSeconds.clamp(minRestSeconds, maxRestSeconds)
        : this.warmupRestSeconds,
    restAlertMode: restAlertMode ?? this.restAlertMode,
    restVibrationEnabled: restVibrationEnabled ?? this.restVibrationEnabled,
    pinnedExerciseIds: pinnedExerciseIds ?? this.pinnedExerciseIds,
    exerciseRestSeconds: exerciseRestSeconds ?? this.exerciseRestSeconds,
    exerciseWeightModes: exerciseWeightModes ?? this.exerciseWeightModes,
    bodyArtSex: _normalizeBodyArtSex(bodyArtSex ?? this.bodyArtSex),
    heatmapTone: _normalizeHeatmapTone(heatmapTone ?? this.heatmapTone),
    recoverySpeed: (recoverySpeed ?? this.recoverySpeed).clamp(0, 2),
    hasCompletedInitialPermissionPrompt:
        hasCompletedInitialPermissionPrompt ??
        this.hasCompletedInitialPermissionPrompt,
    backgroundPermissionPromptDismissedForever:
        backgroundPermissionPromptDismissedForever ??
        this.backgroundPermissionPromptDismissedForever,
  );

  Map<String, Object?> toJson() => {
    'weightUnit': weightUnit.name,
    'remindersEnabled': remindersEnabled,
    'defaultTemplateId': defaultTemplateId,
    'templateOrder': templateOrder,
    'themeMode': themeMode,
    'defaultRestSeconds': defaultRestSeconds,
    'warmupRestSeconds': warmupRestSeconds,
    'restAlertMode': restAlertMode.name,
    'restVibrationEnabled': restVibrationEnabled,
    'pinnedExerciseIds': pinnedExerciseIds,
    'exerciseRestSeconds': exerciseRestSeconds,
    'exerciseWeightModes': exerciseWeightModes,
    'bodyArtSex': bodyArtSex,
    'heatmapTone': heatmapTone,
    'recoverySpeed': recoverySpeed,
    'hasCompletedInitialPermissionPrompt': hasCompletedInitialPermissionPrompt,
    'backgroundPermissionPromptDismissedForever':
        backgroundPermissionPromptDismissedForever,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawUnit = json['weightUnit'];
    final unit = WeightUnit.values.firstWhere(
      (value) => value.name == rawUnit,
      orElse: () => WeightUnit.kg,
    );
    final rawTemplate = json['defaultTemplateId'];
    final rawOrder = json['templateOrder'];
    final templateOrder = _parseNonEmptyStrings(rawOrder);
    final rawRest = json['defaultRestSeconds'];
    final defaultRestSeconds = rawRest is num
        ? rawRest.toInt().clamp(minRestSeconds, maxRestSeconds)
        : defaultRestDurationSeconds;
    final rawWarmupRest = json['warmupRestSeconds'];
    final warmupRestSeconds = rawWarmupRest is num
        ? rawWarmupRest.toInt().clamp(minRestSeconds, maxRestSeconds)
        : defaultWarmupRestDurationSeconds;
    final rawAlertMode = json['restAlertMode'];
    final restAlertMode = RestAlertMode.values.firstWhere(
      (value) => value.name == rawAlertMode,
      orElse: () => RestAlertMode.headphoneOnly,
    );
    final rawVibration = json['restVibrationEnabled'];
    final restVibrationEnabled = rawVibration is bool ? rawVibration : true;
    final pinnedExerciseIds = _parseNonEmptyStrings(json['pinnedExerciseIds']);
    final rawExerciseRest = json['exerciseRestSeconds'];
    final parsedExerciseRest = <String, int>{};
    if (rawExerciseRest is Map) {
      for (final entry in rawExerciseRest.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && key.isNotEmpty && value is num) {
          parsedExerciseRest[key] = value.toInt().clamp(
            minRestSeconds,
            maxRestSeconds,
          );
        }
      }
    }
    final rawExerciseModes = json['exerciseWeightModes'];
    final parsedExerciseModes = <String, String>{};
    if (rawExerciseModes is Map) {
      for (final entry in rawExerciseModes.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String &&
            key.isNotEmpty &&
            (value == 'perSide' || value == 'total')) {
          parsedExerciseModes[key] = value as String;
        }
      }
    }
    return AppSettings(
      weightUnit: unit,
      remindersEnabled: json['remindersEnabled'] == true,
      defaultTemplateId: rawTemplate is String && rawTemplate.isNotEmpty
          ? rawTemplate
          : null,
      templateOrder: templateOrder,
      themeMode:
          json['themeMode'] is String &&
              (json['themeMode'] as String).isNotEmpty
          ? json['themeMode'] as String
          : 'system',
      defaultRestSeconds: defaultRestSeconds,
      warmupRestSeconds: warmupRestSeconds,
      restAlertMode: restAlertMode,
      restVibrationEnabled: restVibrationEnabled,
      pinnedExerciseIds: pinnedExerciseIds,
      exerciseRestSeconds: parsedExerciseRest.isEmpty
          ? const <String, int>{}
          : Map<String, int>.unmodifiable(parsedExerciseRest),
      exerciseWeightModes: parsedExerciseModes.isEmpty
          ? const <String, String>{}
          : Map<String, String>.unmodifiable(parsedExerciseModes),
      bodyArtSex: _normalizeBodyArtSex(json['bodyArtSex']),
      heatmapTone: _normalizeHeatmapTone(json['heatmapTone']),
      recoverySpeed: (json['recoverySpeed'] is num)
          ? (json['recoverySpeed'] as num).toInt().clamp(0, 2)
          : 1,
      hasCompletedInitialPermissionPrompt:
          json['hasCompletedInitialPermissionPrompt'] == true,
      backgroundPermissionPromptDismissedForever:
          json['backgroundPermissionPromptDismissedForever'] == true,
    );
  }

  static String _normalizeBodyArtSex(Object? raw) =>
      raw == 'female' ? 'female' : 'male';

  static String _normalizeHeatmapTone(Object? raw) => switch (raw) {
    'green' || 'blue' || 'mono' || 'ember' => raw as String,
    _ => 'ember',
  };

  static List<String> _parseNonEmptyStrings(Object? raw) => raw is List
      ? raw.whereType<String>().where((id) => id.isNotEmpty).toList()
      : const <String>[];

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.weightUnit == weightUnit &&
      other.remindersEnabled == remindersEnabled &&
      other.defaultTemplateId == defaultTemplateId &&
      _listEquals(other.templateOrder, templateOrder) &&
      other.themeMode == themeMode &&
      other.defaultRestSeconds == defaultRestSeconds &&
      other.warmupRestSeconds == warmupRestSeconds &&
      other.restAlertMode == restAlertMode &&
      other.restVibrationEnabled == restVibrationEnabled &&
      _listEquals(other.pinnedExerciseIds, pinnedExerciseIds) &&
      _mapEquals(other.exerciseRestSeconds, exerciseRestSeconds) &&
      _stringMapEquals(other.exerciseWeightModes, exerciseWeightModes) &&
      other.bodyArtSex == bodyArtSex &&
      other.heatmapTone == heatmapTone &&
      other.recoverySpeed == recoverySpeed &&
      other.hasCompletedInitialPermissionPrompt ==
          hasCompletedInitialPermissionPrompt &&
      other.backgroundPermissionPromptDismissedForever ==
          backgroundPermissionPromptDismissedForever;

  @override
  int get hashCode => Object.hash(
    weightUnit,
    remindersEnabled,
    defaultTemplateId,
    Object.hashAll(templateOrder),
    themeMode,
    defaultRestSeconds,
    warmupRestSeconds,
    restAlertMode,
    restVibrationEnabled,
    Object.hashAll(pinnedExerciseIds),
    Object.hashAllUnordered(
      exerciseRestSeconds.entries.map(
        (entry) => Object.hash(entry.key, entry.value),
      ),
    ),
    Object.hashAllUnordered(
      exerciseWeightModes.entries.map(
        (entry) => Object.hash(entry.key, entry.value),
      ),
    ),
    bodyArtSex,
    heatmapTone,
    recoverySpeed,
    hasCompletedInitialPermissionPrompt,
    backgroundPermissionPromptDismissedForever,
  );

  static bool _listEquals(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (left[index] != right[index]) return false;
    }
    return true;
  }

  static bool _mapEquals(Map<String, int> left, Map<String, int> right) {
    if (left.length != right.length) return false;
    for (final entry in left.entries) {
      if (right[entry.key] != entry.value) return false;
    }
    return true;
  }

  static bool _stringMapEquals(
    Map<String, String> left,
    Map<String, String> right,
  ) {
    if (left.length != right.length) return false;
    for (final entry in left.entries) {
      if (right[entry.key] != entry.value) return false;
    }
    return true;
  }
}
