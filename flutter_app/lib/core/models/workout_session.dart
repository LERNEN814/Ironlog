import 'package:freezed_annotation/freezed_annotation.dart';

import 'exercise_set.dart';

part 'workout_session.freezed.dart';
part 'workout_session.g.dart';

@freezed
abstract class WorkoutSession with _$WorkoutSession {
  const factory WorkoutSession({
    required String id,
    required DateTime startedAt,
    DateTime? endedAt,
    String? templateId,
    String? notes,
    @Default(<ExerciseSet>[]) List<ExerciseSet> sets,
    @Default(<String>[]) List<String> exerciseOrder,
    @Default('completed') String status,
    int? sleepQuality,
    int? energyLevel,
    @Default(2) int schemaVersion,
  }) = _WorkoutSession;

  const WorkoutSession._();

  factory WorkoutSession.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSessionFromJson(json);

  /// A completed session is an immutable historical result, even if a
  /// legacy record happens to have a missing end timestamp.
  bool get isCompleted =>
      status == 'completed' ||
      (endedAt != null && status != 'active' && status != 'paused');

  bool get isPaused => status == 'paused';

  bool get isInProgress => status == 'active';

  /// True for both explicitly paused workouts and live sessions interrupted
  /// by background eviction or process kill.
  bool get isUnfinished => isPaused || isInProgress;

  double get totalVolume => sets
      .where((set) => set.completed)
      .fold<double>(0, (total, set) => total + set.volume);
}
