import 'dart:math' as math;

import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_set.dart';
import '../../../core/models/workout_session.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';

/// Supported classic 1RM estimation formulas.
enum OneRmFormula { epley, brzycki, wathan, lombardi, oconner }

/// Single formula output and weight within a session 1RM breakdown.
class FormulaEstimate {
  const FormulaEstimate({
    required this.formula,
    required this.singleSetKg,
    required this.adjustedKg,
    required this.weight,
  });

  final OneRmFormula formula;
  final double singleSetKg;
  final double adjustedKg;
  final double weight;
}

/// Multi-formula, volume-aware 1RM estimate for one exercise in one session.
class SessionOneRmEstimate {
  const SessionOneRmEstimate({
    required this.sessionId,
    required this.date,
    required this.topSetWeightKg,
    required this.topSetReps,
    required this.qualifyingSetCount,
    required this.singleSetCompositeKg,
    required this.compositeKg,
    required this.multiSetBonusKg,
    required this.confidenceLowKg,
    required this.confidenceHighKg,
    required this.breakdown,
  });

  final String sessionId;
  final DateTime date;
  final double topSetWeightKg;
  final int topSetReps;
  final int qualifyingSetCount;
  final double singleSetCompositeKg;
  final double compositeKg;
  final double multiSetBonusKg;
  final double confidenceLowKg;
  final double confidenceHighKg;
  final List<FormulaEstimate> breakdown;
}

/// Historical summary of estimated 1RM progression for one exercise.
class ExerciseOneRmSummary {
  const ExerciseOneRmSummary({
    required this.exerciseId,
    required this.peak,
    required this.latest,
    required this.history,
  });

  final String exerciseId;
  final SessionOneRmEstimate peak;
  final SessionOneRmEstimate latest;
  final List<SessionOneRmEstimate> history;
}

/// Multi-algorithm, volume-aware 1RM engine.
///
/// Assumes [ExerciseSet.weight] is stored canonically in kilograms regardless
/// of [ExerciseSet.unit].
class OneRmCalculator {
  const OneRmCalculator._();

  static const double _maxEffectiveReps = 30.0;
  static const double _maxMultiSetBonusReps = 3.0;

  /// Evaluates [formula] for [weightKg] and [effectiveReps].
  static double formulaKg(
    OneRmFormula formula,
    double weightKg,
    double effectiveReps,
  ) {
    if (weightKg <= 0) return 0.0;
    if (effectiveReps <= 1.0) return weightKg;

    switch (formula) {
      case OneRmFormula.epley:
        return weightKg * (1.0 + effectiveReps / 30.0);
      case OneRmFormula.brzycki:
        final clampedReps = math.min(effectiveReps, _maxEffectiveReps);
        return weightKg * (36.0 / (37.0 - clampedReps));
      case OneRmFormula.wathan:
        return (100.0 * weightKg) /
            (48.8 + 53.8 * math.exp(-0.075 * effectiveReps));
      case OneRmFormula.lombardi:
        return weightKg * math.pow(effectiveReps, 0.10).toDouble();
      case OneRmFormula.oconner:
        return weightKg * (1.0 + 0.025 * effectiveReps);
    }
  }

  /// Returns rep-range-dependent formula weights summing to `1.0`.
  static Map<OneRmFormula, double> formulaWeightsForReps(
    double effectiveReps,
  ) {
    if (effectiveReps <= 5.0) {
      return const {
        OneRmFormula.epley: 0.25,
        OneRmFormula.brzycki: 0.30,
        OneRmFormula.wathan: 0.25,
        OneRmFormula.lombardi: 0.10,
        OneRmFormula.oconner: 0.10,
      };
    }
    if (effectiveReps <= 10.0) {
      return const {
        OneRmFormula.epley: 0.25,
        OneRmFormula.brzycki: 0.20,
        OneRmFormula.wathan: 0.30,
        OneRmFormula.lombardi: 0.125,
        OneRmFormula.oconner: 0.125,
      };
    }
    return const {
      OneRmFormula.epley: 0.25,
      OneRmFormula.brzycki: 0.05,
      OneRmFormula.wathan: 0.35,
      OneRmFormula.lombardi: 0.20,
      OneRmFormula.oconner: 0.15,
    };
  }

  /// Estimates the 1RM for [exerciseId] within a single [session].
  ///
  /// Returns `null` if [session] has no eligible completed non-warmup sets
  /// with positive weight and reps for [exerciseId].
  static SessionOneRmEstimate? estimateSession(
    WorkoutSession session,
    String exerciseId, {
    Map<String, LegacyExerciseAlias>? legacyAliases,
  }) {
    final targetCanonical = canonicalTalktoFitIdFor(
      exerciseId,
      aliases: legacyAliases,
    );
    final eligible = session.sets
        .where(
          (set) =>
              (set.exerciseId == exerciseId ||
                  canonicalTalktoFitIdFor(
                        set.exerciseId,
                        aliases: legacyAliases,
                      ) ==
                      targetCanonical) &&
              set.completed &&
              set.setType != SetType.warmup &&
              set.effectiveWeight > 0 &&
              set.reps > 0,
        )
        .toList(growable: false);

    if (eligible.isEmpty) return null;

    late _AnchorCandidate anchor;
    var hasAnchor = false;

    for (final set in eligible) {
      final rirExplicit = _explicitRir(set.rpe);
      final r1 = (set.reps + rirExplicit)
          .clamp(1.0, _maxEffectiveReps)
          .toDouble();
      final singleComposite = _weightedCompositeKg(set.effectiveWeight, r1);
      if (!hasAnchor || singleComposite > anchor.singleCompositeKg) {
        anchor = _AnchorCandidate(
          set: set,
          r1: r1,
          rirExplicit: rirExplicit,
          singleCompositeKg: singleComposite,
        );
        hasAnchor = true;
      }
    }

    final wTop = anchor.set.effectiveWeight;
    final rTop = anchor.set.reps;
    final minQualifyingWeight = 0.90 * wTop;
    final minQualifyingReps = math.max(1, (0.75 * rTop).floor());

    var qualifyingSetCount = 0;
    for (final set in eligible) {
      if (set.effectiveWeight >= minQualifyingWeight &&
          set.reps >= minQualifyingReps) {
        qualifyingSetCount++;
      }
    }

    final deltaRaw = qualifyingSetCount <= 1
        ? 0.0
        : 1.45 * math.log(qualifyingSetCount);
    final alpha = _fatigueFactorForTopReps(rTop);
    final cappedBonus = math.min(_maxMultiSetBonusReps, alpha * deltaRaw);
    final deltaFinal = anchor.rirExplicit > 0
        ? math.max(0.0, cappedBonus - 0.75 * anchor.rirExplicit)
        : cappedBonus;
    final rSustained = (anchor.r1 + deltaFinal)
        .clamp(1.0, _maxEffectiveReps)
        .toDouble();

    final weights = formulaWeightsForReps(rSustained);
    final breakdown = <FormulaEstimate>[];
    var compositeKg = 0.0;
    var lowKg = double.infinity;
    var highKg = double.negativeInfinity;

    for (final formula in OneRmFormula.values) {
      final singleSetKg = formulaKg(formula, wTop, anchor.r1);
      final adjustedKg = formulaKg(formula, wTop, rSustained);
      final weight = weights[formula]!;
      compositeKg += adjustedKg * weight;
      if (adjustedKg < lowKg) lowKg = adjustedKg;
      if (adjustedKg > highKg) highKg = adjustedKg;
      breakdown.add(
        FormulaEstimate(
          formula: formula,
          singleSetKg: singleSetKg,
          adjustedKg: adjustedKg,
          weight: weight,
        ),
      );
    }

    return SessionOneRmEstimate(
      sessionId: session.id,
      date: session.startedAt,
      topSetWeightKg: wTop,
      topSetReps: rTop,
      qualifyingSetCount: qualifyingSetCount,
      singleSetCompositeKg: anchor.singleCompositeKg,
      compositeKg: compositeKg,
      multiSetBonusKg: compositeKg - anchor.singleCompositeKg,
      confidenceLowKg: lowKg,
      confidenceHighKg: highKg,
      breakdown: List.unmodifiable(breakdown),
    );
  }

  /// Summarizes chronological 1RM progression for [exerciseId] across
  /// completed [sessions], returning `null` if no session has eligible sets.
  static ExerciseOneRmSummary? summarizeExercise(
    Iterable<WorkoutSession> sessions,
    String exerciseId, {
    Map<String, LegacyExerciseAlias>? legacyAliases,
  }) {
    final completedSessions = sessions.where((s) => s.isCompleted).toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

    final history = <SessionOneRmEstimate>[];
    for (final session in completedSessions) {
      final estimate = estimateSession(
        session,
        exerciseId,
        legacyAliases: legacyAliases,
      );
      if (estimate != null) history.add(estimate);
    }

    if (history.isEmpty) return null;

    var peak = history.first;
    for (final estimate in history.skip(1)) {
      if (estimate.compositeKg > peak.compositeKg) {
        peak = estimate;
      }
    }

    return ExerciseOneRmSummary(
      exerciseId: canonicalTalktoFitIdFor(exerciseId, aliases: legacyAliases),
      peak: peak,
      latest: history.last,
      history: List.unmodifiable(history),
    );
  }

  static double _explicitRir(double? rpe) {
    if (rpe != null && rpe >= 6.0 && rpe <= 10.0) {
      return 10.0 - rpe;
    }
    return 0.0;
  }

  static double _fatigueFactorForTopReps(int rTop) {
    if (rTop <= 3) return 0.70;
    if (rTop <= 7) return 0.85;
    return 1.00;
  }

  static double _weightedCompositeKg(double weightKg, double effectiveReps) {
    final weights = formulaWeightsForReps(effectiveReps);
    var total = 0.0;
    for (final formula in OneRmFormula.values) {
      total += formulaKg(formula, weightKg, effectiveReps) * weights[formula]!;
    }
    return total;
  }
}

class _AnchorCandidate {
  const _AnchorCandidate({
    required this.set,
    required this.r1,
    required this.rirExplicit,
    required this.singleCompositeKg,
  });

  final ExerciseSet set;
  final double r1;
  final double rirExplicit;
  final double singleCompositeKg;
}
