import 'package:freezed_annotation/freezed_annotation.dart';

import 'exercise_template.dart';

part 'workout_routine_template.freezed.dart';
part 'workout_routine_template.g.dart';

@freezed
abstract class WorkoutRoutineExercise with _$WorkoutRoutineExercise {
  const factory WorkoutRoutineExercise({
    required ExerciseTemplate exerciseSnapshot,
    @Default(3) int defaultSets,
    @Default(10) int defaultReps,
    @Default(0) double defaultWeight,
  }) = _WorkoutRoutineExercise;

  const WorkoutRoutineExercise._();

  factory WorkoutRoutineExercise.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRoutineExerciseFromJson(json);
}

@freezed
abstract class WorkoutRoutineTemplate with _$WorkoutRoutineTemplate {
  const factory WorkoutRoutineTemplate({
    required String id,
    required String name,
    String? sourceSessionId,
    @Default(<WorkoutRoutineExercise>[]) List<WorkoutRoutineExercise> exercises,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default(1) int schemaVersion,
  }) = _WorkoutRoutineTemplate;

  const WorkoutRoutineTemplate._();

  factory WorkoutRoutineTemplate.fromJson(Map<String, dynamic> json) =>
      _$WorkoutRoutineTemplateFromJson(json);
}
