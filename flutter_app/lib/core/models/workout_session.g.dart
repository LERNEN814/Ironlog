// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'workout_session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_WorkoutSession _$WorkoutSessionFromJson(Map<String, dynamic> json) =>
    _WorkoutSession(
      id: json['id'] as String,
      startedAt: DateTime.parse(json['startedAt'] as String),
      endedAt: json['endedAt'] == null
          ? null
          : DateTime.parse(json['endedAt'] as String),
      templateId: json['templateId'] as String?,
      notes: json['notes'] as String?,
      sets:
          (json['sets'] as List<dynamic>?)
              ?.map((e) => ExerciseSet.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const <ExerciseSet>[],
      exerciseOrder:
          (json['exerciseOrder'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      status: json['status'] as String? ?? 'completed',
      sleepQuality: (json['sleepQuality'] as num?)?.toInt(),
      energyLevel: (json['energyLevel'] as num?)?.toInt(),
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 2,
    );

Map<String, dynamic> _$WorkoutSessionToJson(_WorkoutSession instance) =>
    <String, dynamic>{
      'id': instance.id,
      'startedAt': instance.startedAt.toIso8601String(),
      'endedAt': instance.endedAt?.toIso8601String(),
      'templateId': instance.templateId,
      'notes': instance.notes,
      'sets': instance.sets.map((e) => e.toJson()).toList(),
      'exerciseOrder': instance.exerciseOrder,
      'status': instance.status,
      'sleepQuality': instance.sleepQuality,
      'energyLevel': instance.energyLevel,
      'schemaVersion': instance.schemaVersion,
    };
