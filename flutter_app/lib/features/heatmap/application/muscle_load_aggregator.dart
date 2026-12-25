import 'dart:math' as math;

import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../domain/ironlog_muscle_mapping.dart';
import 'muscle_stimulus_engine.dart';

/// Converts completed sets into a normalized muscle load map keyed by IronLog
/// canonical muscle IDs (`pectorals`, `quadriceps`, `lats`, ...).
///
/// Powered by the unified multi-set, relative-intensity-aware
/// [computeSessionMuscleStimulusByGymId] engine so load heatmaps and recovery
/// fatigue share the exact same biomechanical stimulus model (aligned with
/// `OneRmCalculator`), independent of kg/lb display units.
Map<String, double> aggregateMuscleScores({
  required Iterable<WorkoutSession> sessions,
  required Iterable<ExerciseTemplate> templates,
  DateTime? rangeStart,
  DateTime? rangeEnd,
  Map<String, double>? referenceOneRmByExercise,
  double minBaselineFloor = 0.0,
  Map<String, TalktoFitExerciseMeta>? metaByClipId,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final normalizedStart = rangeStart == null
      ? null
      : rangeStart.isUtc
      ? rangeStart
      : DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
  final normalizedEnd = rangeEnd == null
      ? null
      : rangeEnd.isUtc
      ? DateTime.utc(
          rangeEnd.year,
          rangeEnd.month,
          rangeEnd.day,
          23,
          59,
          59,
          999,
        )
      : DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day, 23, 59, 59, 999);

  final templateById = {
    for (final template in templates) template.id: template,
  };
  final refOneRm =
      referenceOneRmByExercise ?? computeReferenceOneRmByExercise(sessions);

  final loadsByIronLogId = <String, double>{};
  for (final session in sessions) {
    if (!session.isCompleted) continue;
    final sessionTime = session.startedAt;
    if (normalizedStart != null && sessionTime.isBefore(normalizedStart)) {
      continue;
    }
    if (normalizedEnd != null && sessionTime.isAfter(normalizedEnd)) {
      continue;
    }

    final sessionStimulus = computeSessionMuscleStimulusByGymId(
      session: session,
      templatesById: templateById,
      referenceOneRmByExercise: refOneRm,
      metaByClipId: metaByClipId,
      legacyAliases: legacyAliases,
    );
    for (final entry in sessionStimulus.entries) {
      final ironLogId = toIronLogMuscleId(entry.key);
      loadsByIronLogId[ironLogId] =
          (loadsByIronLogId[ironLogId] ?? 0.0) + entry.value;
    }
  }

  if (loadsByIronLogId.isEmpty) return const <String, double>{};
  final values = loadsByIronLogId.values.toList()..sort();
  final p95Index = ((values.length - 1) * .95).round();
  final rawBaseline = values[p95Index];
  final baseline = math.max(
    rawBaseline <= 0 ? 1.0 : rawBaseline,
    minBaselineFloor > 0 ? minBaselineFloor : 0.0,
  );
  return {
    for (final entry in loadsByIronLogId.entries)
      entry.key: (entry.value / baseline).clamp(0.0, 1.0).toDouble(),
  };
}

double totalCompletedVolume(Iterable<WorkoutSession> sessions) =>
    sessions.fold<double>(0, (sum, session) => sum + session.totalVolume);
