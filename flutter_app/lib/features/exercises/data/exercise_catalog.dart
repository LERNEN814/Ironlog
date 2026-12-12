import '../../../core/models/exercise_template.dart';

const exerciseDatasetCommit = '7455efae41b330c265e7cd4b78dfa848e7ce5ebd';

/// Categories accepted by the template editor. The upstream dataset uses
/// body-part labels such as `back` and `chest`, so unknown labels are treated
/// as strength exercises instead of being passed into a closed dropdown.
const supportedExerciseCategories = <String>{'strength', 'cardio', 'mobility'};

String normalizeExerciseCategory(String? value) {
  final category = value?.trim().toLowerCase();
  return supportedExerciseCategories.contains(category)
      ? category!
      : 'strength';
}

/// Maps the upstream dataset's broad labels to IronLog's stable heatmap IDs.
/// The mapping is intentionally local so the app is independent of upstream
/// names and can migrate labels without changing historical records.
const exerciseMuscleAliases = <String, String>{
  'pectorals': 'pectorals',
  'chest': 'pectorals',
  'delts': 'deltoids',
  'shoulders': 'deltoids',
  'biceps': 'biceps',
  'triceps': 'triceps',
  'abs': 'abs',
  'waist': 'abs',
  'lats': 'lats',
  'back': 'lats',
  'traps': 'trapezius',
  'trapezius': 'trapezius',
  'glutes': 'glutes',
  'quads': 'quadriceps',
  'quadriceps': 'quadriceps',
  'hamstrings': 'hamstrings',
  'calves': 'calves',
  'forearms': 'forearms',
  'lower back': 'lower_back',
};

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
