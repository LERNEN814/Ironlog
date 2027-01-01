import '../../../core/models/exercise_template.dart';

const exerciseDatasetCommit = '7455efae41b330c265e7cd4b78dfa848e7ce5ebd';
const talktofitDatasetVersion = 'v2.0.0';
const talktofitAttribution = 'TalktoFit 3D Exercises (MIT) · gym3d (MIT)';

/// Categories accepted by the template editor.
const supportedExerciseCategories = <String>{'strength', 'cardio', 'mobility'};

String normalizeExerciseCategory(String? value) {
  final category = value?.trim().toLowerCase();
  return supportedExerciseCategories.contains(category)
      ? category!
      : 'strength';
}

/// Maps upstream dataset muscle labels to IronLog's canonical heatmap IDs.
const exerciseMuscleAliases = <String, String>{
  'pectorals': 'pectorals',
  'chest': 'pectorals',
  'delts': 'deltoids',
  'shoulders': 'deltoids',
  'front delts': 'deltoids',
  'side delts': 'deltoids',
  'rear delts': 'rear_deltoids',
  'rear_deltoids': 'rear_deltoids',
  'biceps': 'biceps',
  'triceps': 'triceps',
  'abs': 'abs',
  'waist': 'abs',
  'core': 'abs',
  'hip flexors': 'abs',
  'obliques': 'obliques',
  'lats': 'lats',
  'back': 'lats',
  'upper back': 'lats',
  'traps': 'trapezius',
  'trapezius': 'trapezius',
  'neck': 'trapezius',
  'glutes': 'glutes',
  'quads': 'quadriceps',
  'quadriceps': 'quadriceps',
  'adductors': 'adductors',
  'abductors': 'abductors',
  'hamstrings': 'hamstrings',
  'calves': 'calves',
  'tibialis': 'calves',
  'forearms': 'forearms',
  'lower back': 'lower_back',
  'lower_back': 'lower_back',
};

/// One common form mistake bundled with a TalktoFit 3D clip.
class TalktoFitMistake {
  const TalktoFitMistake({
    required this.id,
    required this.region,
    required this.label,
    required this.labelZh,
  });

  factory TalktoFitMistake.fromJson(Map<String, dynamic> json) =>
      TalktoFitMistake(
        id: (json['id'] as String? ?? '').trim(),
        region: (json['region'] as String? ?? '').trim(),
        label: (json['label'] as String? ?? '').trim(),
        labelZh:
            (json['labelZh'] as String? ?? json['label'] as String? ?? '')
                .trim(),
      );

  final String id;
  final String region;
  final String label;
  final String labelZh;
}

/// Companion metadata for a TalktoFit 3D clip (mistakes & biomechanical muscle shares).
class TalktoFitExerciseMeta {
  const TalktoFitExerciseMeta({
    required this.clipId,
    this.mistakes = const <TalktoFitMistake>[],
    this.muscleShares = const <String, double>{},
  });

  final String clipId;
  final List<TalktoFitMistake> mistakes;

  /// Normalized per-muscle activation shares `(0.0, 1.0]` keyed by GymMane
  /// canonical muscle IDs (`chest`, `quads`, `glutes`, `back`, ...).
  final Map<String, double> muscleShares;
}

/// Preserved mapping for a historical `exercise-dataset:XXXX` ID.
class LegacyExerciseAlias {
  const LegacyExerciseAlias({
    required this.legacyId,
    required this.name,
    required this.nameZh,
    required this.targetMuscles,
    this.talktofitId,
    this.equipment,
    this.bodyPart,
  });

  factory LegacyExerciseAlias.fromJson(
    String legacyId,
    Map<String, dynamic> json,
  ) => LegacyExerciseAlias(
    legacyId: legacyId,
    talktofitId: (json['talktofitId'] as String?)?.trim().isNotEmpty == true
        ? (json['talktofitId'] as String).trim()
        : null,
    name: (json['name'] as String? ?? legacyId).trim(),
    nameZh: (json['nameZh'] as String? ?? json['name'] as String? ?? legacyId)
        .trim(),
    targetMuscles: (json['targetMuscles'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .where((m) => m.trim().isNotEmpty)
        .toList(growable: false),
    equipment: (json['equipment'] as String?)?.trim(),
    bodyPart: (json['bodyPart'] as String?)?.trim(),
  );

  final String legacyId;
  final String? talktofitId;
  final String name;
  final String nameZh;
  final List<String> targetMuscles;
  final String? equipment;
  final String? bodyPart;

  ExerciseTemplate toFallbackTemplate() {
    final now = DateTime.utc(2026, 1, 1);
    return ExerciseTemplate(
      id: legacyId,
      name: name,
      category: bodyPart == 'cardio' ? 'cardio' : 'strength',
      bodyPart: bodyPart,
      equipment: equipment,
      targetMuscleIds: targetMuscles,
      mediaGifPath: talktofitId != null ? 'talktofit:$talktofitId' : null,
      attribution: talktofitId != null ? talktofitAttribution : null,
      source: 'legacy-alias',
      createdAt: now,
      updatedAt: now,
    );
  }
}

/// Extracts the TalktoFit 3D clip ID for [exercise] when available directly or
/// via [legacyAliases].
String? extractTalktoFitClipId(
  ExerciseTemplate exercise, {
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final media = exercise.mediaGifPath?.trim();
  if (media != null && media.startsWith('talktofit:')) {
    final clip = media.substring('talktofit:'.length).trim();
    if (clip.isNotEmpty) return clip;
  }
  if (exercise.id.startsWith('talktofit:')) {
    final clip = exercise.id.substring('talktofit:'.length).trim();
    if (clip.isNotEmpty) return clip;
  }
  final alias = legacyAliases?[exercise.id];
  if (alias?.talktofitId != null && alias!.talktofitId!.isNotEmpty) {
    return alias.talktofitId;
  }
  return null;
}

/// Returns the bundled 3D keyframe WebP thumbnail asset path for [exercise]
/// when backed by a TalktoFit 3D clip, or `null` for unmapped custom exercises.
String? talktofitThumbAssetPath(
  ExerciseTemplate exercise, {
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final clipId = extractTalktoFitClipId(
    exercise,
    legacyAliases: legacyAliases,
  );
  if (clipId == null) return null;
  return 'assets/exercises/thumbs/$clipId.webp';
}

/// Parses a normalized TalktoFit catalog entry from `talktofit_exercises.json`.
ExerciseTemplate exerciseTemplateFromTalktoFit(Map<String, dynamic> record) {
  final now = DateTime.now().toUtc();
  final clipId = (record['id'] as String).trim();
  final rawMuscles = (record['target_muscles'] as List<dynamic>? ?? const [])
      .whereType<String>()
      .map((value) => exerciseMuscleAliases[value.toLowerCase()] ?? value)
      .where((value) => value.isNotEmpty)
      .toSet()
      .toList(growable: false);
  return ExerciseTemplate(
    id: 'talktofit:$clipId',
    name: (record['name'] as String).trim(),
    category: normalizeExerciseCategory(record['category'] as String?),
    bodyPart: (record['body_part'] as String?)?.trim().toLowerCase(),
    equipment: (record['equipment'] as String?)?.trim(),
    targetMuscleIds: rawMuscles,
    mediaGifPath: 'talktofit:$clipId',
    attribution: talktofitAttribution,
    source: 'cihataykas/talktofit-3d-exercises@$talktofitDatasetVersion',
    createdAt: now,
    updatedAt: now,
  );
}

/// Legacy parser kept for backward-compatibility tests & migration tooling.
ExerciseTemplate exerciseTemplateFromDataset(Map<String, dynamic> record) {
  final now = DateTime.now().toUtc();
  final target = (record['target'] as String?)?.toLowerCase();
  final secondary = (record['secondary_muscles'] as List<dynamic>? ?? const [])
      .whereType<String>()
      .map((value) => value.toLowerCase());
  final muscles = <String>{
    if (target != null) exerciseMuscleAliases[target] ?? target,
    ...secondary.map((value) => exerciseMuscleAliases[value] ?? value),
  }.where((value) => value.isNotEmpty).toList(growable: false);
  final steps =
      ((record['instruction_steps'] as Map?)?['zh'] as List<dynamic>?)
          ?.whereType<String>()
          .toList(growable: false) ??
      ((record['instruction_steps'] as Map?)?['en'] as List<dynamic>?)
          ?.whereType<String>()
          .toList(growable: false) ??
      const <String>[];
  return ExerciseTemplate(
    id: 'exercise-dataset:${record['id']}',
    name: record['name'] as String,
    category: normalizeExerciseCategory(record['category'] as String?),
    bodyPart: (record['body_part'] as String?)?.trim().toLowerCase(),
    equipment: record['equipment'] as String?,
    targetMuscleIds: muscles,
    mediaImagePath: _assetPath(record['image'] as String?),
    mediaGifPath: _assetPath(record['gif_url'] as String?),
    instructionSteps: steps,
    attribution: record['attribution'] as String?,
    source: 'hasaneyldrm/exercises-dataset@$exerciseDatasetCommit',
    createdAt: now,
    updatedAt: now,
  );
}

String? _assetPath(String? path) {
  if (path == null || path.isEmpty) return null;
  return 'assets/exercises/$path';
}
