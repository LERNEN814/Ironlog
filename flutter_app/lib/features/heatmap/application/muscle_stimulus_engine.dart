import 'dart:math' as math;

import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_set.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../analytics/domain/one_rm_calculator.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../domain/ironlog_muscle_mapping.dart';

/// Weight applied to `SetType.warmup` sets when accumulating load & recovery
/// stimulus (kept intentionally minimal so warmups barely register fatigue).
const double kWarmupSetStimulusFactor = 0.15;

/// Resolves the canonical training timestamp bound to [session.startedAt]'s
/// calendar date.
///
/// Uses [session.endedAt] only when it falls on or after [session.startedAt]
/// and within a realistic single-session window (<= 6 hours); otherwise
/// anchors strictly to [session.startedAt] so edited, backfilled, imported, or
/// late-closed historical workouts are never misattributed to "today".
DateTime effectiveWorkoutTimestamp(WorkoutSession session) {
  final startUtc = session.startedAt.toUtc();
  final endUtc = session.endedAt?.toUtc();
  if (endUtc != null &&
      !endUtc.isBefore(startUtc) &&
      endUtc.difference(startUtc) <= const Duration(hours: 6)) {
    return endUtc;
  }
  return startUtc;
}

/// Computes each exercise's peak multi-formula, volume-aware 1RM (`compositeKg`)
/// in a single O(sessions) pass over completed [sessions].
Map<String, double> computeReferenceOneRmByExercise(
  Iterable<WorkoutSession> sessions, {
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final peakByExercise = <String, double>{};
  for (final session in sessions) {
    if (!session.isCompleted) continue;
    final exerciseIds = <String>{};
    for (final set in session.sets) {
      if (set.completed &&
          set.setType != SetType.warmup &&
          set.effectiveWeight > 0 &&
          set.reps > 0) {
        exerciseIds.add(
          canonicalTalktoFitIdFor(set.exerciseId, aliases: legacyAliases),
        );
      }
    }
    for (final exId in exerciseIds) {
      final estimate = OneRmCalculator.estimateSession(
        session,
        exId,
        legacyAliases: legacyAliases,
      );
      if (estimate == null) continue;
      final existing = peakByExercise[exId] ?? 0.0;
      if (estimate.compositeKg > existing) {
        peakByExercise[exId] = estimate.compositeKg;
      }
    }
  }
  return peakByExercise;
}

/// Resolves biomechanical per-muscle activation shares `(0.0, 1.0]` keyed by
/// GymMane canonical muscle IDs (`chest`, `quads`, `glutes`, `back`, ...).
///
/// Prefers TalktoFit's measured `muscle_shares` when available for the
/// template's 3D clip, falling back to `primary = 1.0 / secondary = 0.5` for
/// custom exercises or unmapped aliases.
Map<String, double> resolveGymMuscleShares(
  ExerciseTemplate template, {
  Map<String, TalktoFitExerciseMeta>? metaByClipId,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final effectiveMeta = metaByClipId ?? talktofitExerciseMetaByClipId;
  final effectiveAliases = legacyAliases ?? legacyExerciseAliases;
  final clipId = extractTalktoFitClipId(
    template,
    legacyAliases: effectiveAliases,
  );
  if (clipId != null) {
    final shares = effectiveMeta[clipId]?.muscleShares;
    if (shares != null && shares.isNotEmpty) {
      return shares;
    }
  }

  final fallback = <String, double>{};
  for (var i = 0; i < template.targetMuscleIds.length; i++) {
    final gymId = toGymManeMuscleId(template.targetMuscleIds[i]);
    if (gymId == null) continue;
    final weight = i == 0 ? 1.0 : 0.5;
    final existing = fallback[gymId] ?? 0.0;
    if (weight > existing) {
      fallback[gymId] = weight;
    }
  }
  return fallback;
}

/// Computes unified multi-set, relative-intensity-aware muscle stimulus for one
/// completed [session], returned keyed by GymMane canonical muscle IDs.
///
/// Design aligned with [OneRmCalculator]:
/// - Uses each exercise's multi-formula volume-aware reference 1RM
///   (`referenceOneRmByExercise`) so relative load `%1RM` and proximity to
///   failure reflect true strength capacity.
/// - Aggregates sets per `(session, exercise)` and applies a logarithmic
///   multi-set volume synergy factor `1 + 0.14 * ln(qualifyingWorkingSets)`
///   (capped at `1.30x`) so sustained multi-set volume (`5x12@80kg`) registers
///   meaningfully deeper load & neuromuscular fatigue than isolated single sets
///   (`1x12@80kg`).
/// - Discounts `SetType.warmup` sets to [kWarmupSetStimulusFactor] (`0.15x`)
///   and rewards `SetType.drop` (`1.15x`) / `SetType.failure` (`1.20x`).
/// - Distributes stimulus across muscles using biomechanical `muscle_shares`.
Map<String, double> computeSessionMuscleStimulusByGymId({
  required WorkoutSession session,
  required Map<String, ExerciseTemplate> templatesById,
  required Map<String, double> referenceOneRmByExercise,
  Map<String, TalktoFitExerciseMeta>? metaByClipId,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  if (!session.isCompleted) return const <String, double>{};

  final completedByExercise = <String, List<ExerciseSet>>{};
  final rawIdByCanonical = <String, String>{};
  for (final set in session.sets) {
    if (!set.completed) continue;
    final canonicalId = canonicalTalktoFitIdFor(
      set.exerciseId,
      aliases: legacyAliases,
    );
    completedByExercise.putIfAbsent(canonicalId, () => []).add(set);
    rawIdByCanonical.putIfAbsent(canonicalId, () => set.exerciseId);
  }
  if (completedByExercise.isEmpty) return const <String, double>{};

  final stimulusByGymId = <String, double>{};

  for (final entry in completedByExercise.entries) {
    final canonicalId = entry.key;
    final rawId = rawIdByCanonical[canonicalId] ?? canonicalId;
    final sets = entry.value;
    final template = templatesById[canonicalId] ?? templatesById[rawId];
    if (template == null) continue;

    final shares = resolveGymMuscleShares(
      template,
      metaByClipId: metaByClipId,
      legacyAliases: legacyAliases,
    );
    if (shares.isEmpty) continue;

    final refOneRm =
        referenceOneRmByExercise[canonicalId] ??
        referenceOneRmByExercise[rawId] ??
        OneRmCalculator.estimateSession(
          session,
          canonicalId,
          legacyAliases: legacyAliases,
        )?.compositeKg ??
        0.0;

    final exerciseStimulus = _computeExerciseSessionStimulus(
      sets: sets,
      referenceOneRmKg: refOneRm,
    );
    if (exerciseStimulus <= 0) continue;

    for (final shareEntry in shares.entries) {
      stimulusByGymId[shareEntry.key] =
          (stimulusByGymId[shareEntry.key] ?? 0.0) +
          exerciseStimulus * shareEntry.value;
    }
  }

  return stimulusByGymId;
}

double _computeExerciseSessionStimulus({
  required List<ExerciseSet> sets,
  required double referenceOneRmKg,
}) {
  if (sets.isEmpty) return 0.0;

  var warmupStimulus = 0.0;
  var workingStimulus = 0.0;
  final workingSets = <ExerciseSet>[];

  for (final set in sets) {
    if (set.reps <= 0 && set.effectiveWeight <= 0) continue;
    final baseSetStimulus = _singleSetStimulus(set, referenceOneRmKg);
    if (set.setType == SetType.warmup) {
      warmupStimulus += baseSetStimulus * kWarmupSetStimulusFactor;
    } else {
      workingSets.add(set);
      workingStimulus += baseSetStimulus * _workingSetTypeFactor(set.setType);
    }
  }

  if (workingSets.isEmpty) return warmupStimulus;

  // Match OneRmCalculator's qualifying hard-set anchor so multi-set sustained
  // capacity scales load & fatigue smoothly without double-counting junk sets.
  final qualifyingCount = _countQualifyingWorkingSets(workingSets);
  final multiSetFactor = qualifyingCount <= 1
      ? 1.0
      : (1.0 + 0.14 * math.log(qualifyingCount)).clamp(1.0, 1.30);

  return workingStimulus * multiSetFactor + warmupStimulus;
}

double _singleSetStimulus(ExerciseSet set, double referenceOneRmKg) {
  final weight = set.effectiveWeight;
  final reps = set.reps;

  if (weight > 0 && referenceOneRmKg > 0) {
    final relIntensity = (weight / referenceOneRmKg).clamp(0.35, 1.05);
    // Mechanical tension increases with %1RM.
    final intensityFactor = (0.55 + 0.55 * relIntensity).clamp(0.68, 1.15);

    // Estimate proximity to failure either from logged RPE or from reps
    // performed relative to the theoretical max reps at this %1RM.
    final double proximityFactor;
    final rpe = set.rpe;
    if (rpe != null && rpe >= 6.0 && rpe <= 10.0) {
      proximityFactor = (0.68 + 0.085 * (rpe - 6.0)).clamp(0.68, 1.05);
    } else {
      final inverseEpleyMaxReps = relIntensity >= 0.99
          ? 1.0
          : ((1.0 / relIntensity - 1.0) * 30.0).clamp(1.0, 24.0);
      final effortRatio = (reps / inverseEpleyMaxReps).clamp(0.25, 1.25);
      proximityFactor = (0.68 + 0.36 * effortRatio).clamp(0.72, 1.15);
    }

    return intensityFactor * proximityFactor;
  }

  // Bodyweight / uncalibrated-weight fallback: gentle concave rep curve around
  // a standard 10-rep working set so bodyweight workouts remain well balanced.
  final effectiveReps = reps <= 0 ? 10 : reps.clamp(1, 30);
  return math.pow(effectiveReps / 10.0, 0.42).toDouble().clamp(0.65, 1.35);
}

double _workingSetTypeFactor(SetType setType) => switch (setType) {
  SetType.warmup => kWarmupSetStimulusFactor,
  SetType.working => 1.00,
  SetType.drop => 1.15,
  SetType.failure => 1.20,
};

int _countQualifyingWorkingSets(List<ExerciseSet> workingSets) {
  if (workingSets.length <= 1) return workingSets.length;

  final hasWeighted = workingSets.any((s) => s.effectiveWeight > 0);
  if (hasWeighted) {
    ExerciseSet anchor = workingSets.first;
    var bestScore = -1.0;
    for (final set in workingSets) {
      if (set.effectiveWeight <= 0 || set.reps <= 0) continue;
      final score = OneRmCalculator.formulaKg(
        OneRmFormula.epley,
        set.effectiveWeight,
        set.reps.toDouble(),
      );
      if (score > bestScore) {
        bestScore = score;
        anchor = set;
      }
    }
    final minWeight = 0.90 * anchor.effectiveWeight;
    final minReps = math.max(1, (0.75 * anchor.reps).floor());
    var count = 0;
    for (final set in workingSets) {
      if (set.effectiveWeight >= minWeight && set.reps >= minReps) {
        count += 1;
      }
    }
    return math.max(1, count);
  }

  final maxReps = workingSets.fold<int>(
    1,
    (best, s) => s.reps > best ? s.reps : best,
  );
  final minReps = math.max(1, (0.75 * maxReps).floor());
  var count = 0;
  for (final set in workingSets) {
    if (set.reps >= minReps) count += 1;
  }
  return math.max(1, count);
}
