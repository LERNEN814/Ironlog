// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_routine_template.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_WorkoutRoutineExercise _$WorkoutRoutineExerciseFromJson(
  Map<String, dynamic> json,
) => _WorkoutRoutineExercise(
  exerciseSnapshot: ExerciseTemplate.fromJson(
    json['exerciseSnapshot'] as Map<String, dynamic>,
  ),
  defaultSets: (json['defaultSets'] as num?)?.toInt() ?? 3,
  defaultReps: (json['defaultReps'] as num?)?.toInt() ?? 10,
  defaultWeight: (json['defaultWeight'] as num?)?.toDouble() ?? 0,
);

Map<String, dynamic> _$WorkoutRoutineExerciseToJson(
  _WorkoutRoutineExercise instance,
) => <String, dynamic>{
  'exerciseSnapshot': instance.exerciseSnapshot.toJson(),
  'defaultSets': instance.defaultSets,
  'defaultReps': instance.defaultReps,
  'defaultWeight': instance.defaultWeight,
};

_WorkoutRoutineTemplate _$WorkoutRoutineTemplateFromJson(
  Map<String, dynamic> json,
) => _WorkoutRoutineTemplate(
  id: json['id'] as String,
  name: json['name'] as String,
  sourceSessionId: json['sourceSessionId'] as String?,
  exercises:
      (json['exercises'] as List<dynamic>?)
          ?.map(
            (e) => WorkoutRoutineExercise.fromJson(e as Map<String, dynamic>),
          )
          .toList() ??
      const <WorkoutRoutineExercise>[],
  createdAt: DateTime.parse(json['createdAt'] as String),
  updatedAt: DateTime.parse(json['updatedAt'] as String),
  schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
);

Map<String, dynamic> _$WorkoutRoutineTemplateToJson(
  _WorkoutRoutineTemplate instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'sourceSessionId': instance.sourceSessionId,
  'exercises': instance.exercises.map((e) => e.toJson()).toList(),
  'createdAt': instance.createdAt.toIso8601String(),
  'updatedAt': instance.updatedAt.toIso8601String(),
  'schemaVersion': instance.schemaVersion,
};
