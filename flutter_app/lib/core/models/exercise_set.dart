import 'package:freezed_annotation/freezed_annotation.dart';

import 'domain_enums.dart';

part 'exercise_set.freezed.dart';
part 'exercise_set.g.dart';

@freezed
abstract class ExerciseSet with _$ExerciseSet {
  const factory ExerciseSet({
    required String id,
    required String exerciseId,
    required int setIndex,
    required int reps,
    required double weight,
    @Default(WeightUnit.kg) WeightUnit unit,
    double? rpe,
    @Default(SetType.working) SetType setType,
    @Default(false) bool completed,
    String? note,
    @Default(false) bool isPerSideWeight,
  }) = _ExerciseSet;

  const ExerciseSet._();

  factory ExerciseSet.fromJson(Map<String, dynamic> json) =>
      _$ExerciseSetFromJson(json);

  /// Total load in kilograms (`weight * 2` when logged per-side).
  double get effectiveWeight => isPerSideWeight ? weight * 2 : weight;

  double get volume => effectiveWeight * reps;

  bool get hasValidInput =>
      exerciseId.trim().isNotEmpty &&
      setIndex >= 0 &&
      reps > 0 &&
      weight >= 0 &&
      (rpe == null || (rpe! >= 0 && rpe! <= 10));
}
