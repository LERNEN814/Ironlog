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
    this.restAlertMode = RestAlertMode.headphoneOnly,
    this.restVibrationEnabled = true,
    this.pinnedExerciseIds = const <String>[],
    this.exerciseRestSeconds = const <String, int>{},
    this.bodyArtSex = 'male',
    this.heatmapTone = 'ember',
  });

  static const int minRestSeconds = 30;
  static const int maxRestSeconds = 600;
  static const int defaultRestDurationSeconds = 90;

  final WeightUnit weightUnit;
  final bool remindersEnabled;
  final String? defaultTemplateId;
  final List<String> templateOrder;
  final String themeMode;
  final int defaultRestSeconds;
  final RestAlertMode restAlertMode;
  final bool restVibrationEnabled;
  final List<String> pinnedExerciseIds;
  final Map<String, int> exerciseRestSeconds;
  final String bodyArtSex;
  final String heatmapTone;

  static const defaults = AppSettings();

  AppSettings copyWith({
    WeightUnit? weightUnit,
    bool? remindersEnabled,
    String? defaultTemplateId,
    bool clearDefaultTemplate = false,
    List<String>? templateOrder,
    String? themeMode,
    int? defaultRestSeconds,
    RestAlertMode? restAlertMode,
    bool? restVibrationEnabled,
    List<String>? pinnedExerciseIds,
    Map<String, int>? exerciseRestSeconds,
    String? bodyArtSex,
    String? heatmapTone,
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
    restAlertMode: restAlertMode ?? this.restAlertMode,
    restVibrationEnabled: restVibrationEnabled ?? this.restVibrationEnabled,
    pinnedExerciseIds: pinnedExerciseIds ?? this.pinnedExerciseIds,
    exerciseRestSeconds: exerciseRestSeconds ?? this.exerciseRestSeconds,
    bodyArtSex: _normalizeBodyArtSex(bodyArtSex ?? this.bodyArtSex),
    heatmapTone: _normalizeHeatmapTone(heatmapTone ?? this.heatmapTone),
  );

  Map<String, Object?> toJson() => {
    'weightUnit': weightUnit.name,
    'remindersEnabled': remindersEnabled,
    'defaultTemplateId': defaultTemplateId,
    'templateOrder': templateOrder,
    'themeMode': themeMode,
    'defaultRestSeconds': defaultRestSeconds,
    'restAlertMode': restAlertMode.name,
    'restVibrationEnabled': restVibrationEnabled,
    'pinnedExerciseIds': pinnedExerciseIds,
    'exerciseRestSeconds': exerciseRestSeconds,
    'bodyArtSex': bodyArtSex,
    'heatmapTone': heatmapTone,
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
      restAlertMode: restAlertMode,
      restVibrationEnabled: restVibrationEnabled,
      pinnedExerciseIds: pinnedExerciseIds,
      exerciseRestSeconds: parsedExerciseRest.isEmpty
          ? const <String, int>{}
          : Map<String, int>.unmodifiable(parsedExerciseRest),
      bodyArtSex: _normalizeBodyArtSex(json['bodyArtSex']),
      heatmapTone: _normalizeHeatmapTone(json['heatmapTone']),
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
      other.restAlertMode == restAlertMode &&
      other.restVibrationEnabled == restVibrationEnabled &&
      _listEquals(other.pinnedExerciseIds, pinnedExerciseIds) &&
      _mapEquals(other.exerciseRestSeconds, exerciseRestSeconds) &&
      other.bodyArtSex == bodyArtSex &&
      other.heatmapTone == heatmapTone;

  @override
  int get hashCode => Object.hash(
    weightUnit,
    remindersEnabled,
    defaultTemplateId,
    Object.hashAll(templateOrder),
    themeMode,
    defaultRestSeconds,
    restAlertMode,
    restVibrationEnabled,
    Object.hashAll(pinnedExerciseIds),
    Object.hashAllUnordered(
      exerciseRestSeconds.entries.map(
        (entry) => Object.hash(entry.key, entry.value),
      ),
    ),
    bodyArtSex,
    heatmapTone,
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
}
