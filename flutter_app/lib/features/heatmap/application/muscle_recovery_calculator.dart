import 'dart:math' as math;

import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../domain/ironlog_muscle_mapping.dart';
import 'muscle_stimulus_engine.dart';

export 'muscle_stimulus_engine.dart' show effectiveWorkoutTimestamp;

/// GymMane-faithful per-muscle baseline recovery hours (14 anatomical groups).
const Map<String, double> kMuscleRecoveryHours = <String, double>{
  'chest': 60,
  'back': 60,
  'lowerback': 72,
  'quads': 72,
  'hamstrings': 72,
  'glutes': 72,
  'shoulders': 48,
  'trapezius': 48,
  'biceps': 48,
  'triceps': 48,
  'forearm': 36,
  'calves': 36,
  'abdomen': 36,
  'obliques': 36,
};

/// GymMane recovery speed multipliers: `0 = fast`, `1 = normal`, `2 = slow`.
const List<double> kRecoverySpeedMultipliers = <double>[0.75, 1.0, 1.4];

/// Effective multi-set stimulus dose corresponding to `0%` recovery.
const double kFullMuscleFatigue = 8.5;

/// Lookback horizon matching GymMane (`8 days`).
const double kRecoveryLookbackHours = 24.0 * 8.0;

String localizedRecoverySpeedLabel(int speed) => switch (speed.clamp(0, 2)) {
  0 => '较快',
  2 => '较慢',
  _ => '标准',
};

/// Snapshot of current per-muscle recovery (`0.0..1.0`) and recovery projections.
class MuscleRecoverySnapshot {
  MuscleRecoverySnapshot._({
    required this.recoveryByGymId,
    required this.fatigueByGymId,
    required this.overallPercent,
    required this.stillRecoveringIds,
    required this._evaluatedAt,
    required this._recentDoses,
    required this._speedMultiplier,
  });

  final Map<String, double> recoveryByGymId;
  final Map<String, double> fatigueByGymId;
  final int overallPercent;
  final List<String> stillRecoveringIds;

  final DateTime _evaluatedAt;
  final List<_SessionMuscleDose> _recentDoses;
  final double _speedMultiplier;

  double recoveryOf(String gymMuscleId) =>
      (recoveryByGymId[gymMuscleId] ?? 1.0).clamp(0.0, 1.0);

  /// Estimated hours until [gymMuscleId] reaches [target] recovery (`0.5` or `0.8`),
  /// or `null` when already at or above [target].
  int? hoursUntil(String gymMuscleId, double target) {
    final limit = kFullMuscleFatigue * (1.0 - target.clamp(0.0, 0.99));
    if (_fatigueAt(gymMuscleId, _evaluatedAt) <= limit) return null;
    var lo = 1;
    var hi = 24 * 9;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_fatigueAt(gymMuscleId, _evaluatedAt.add(Duration(hours: mid))) <=
          limit) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }

  int? hoursUntilHalf(String gymMuscleId) => hoursUntil(gymMuscleId, 0.5);

  int? hoursUntilReady(String gymMuscleId) => hoursUntil(gymMuscleId, 0.8);

  double _fatigueAt(String gymMuscleId, DateTime at) {
    var total = 0.0;
    for (final entry in _recentDoses) {
      final dose = entry.doseByGymId[gymMuscleId];
      if (dose == null || dose <= 0) continue;
      final hours = at.difference(entry.sessionTime).inMinutes / 60.0;
      if (hours < 0 || hours > kRecoveryLookbackHours) continue;
      total += dose * math.exp(-hours / _tau(gymMuscleId, dose, _speedMultiplier));
    }
    return total;
  }
}

class _SessionMuscleDose {
  const _SessionMuscleDose({
    required this.sessionTime,
    required this.doseByGymId,
  });

  final DateTime sessionTime;
  final Map<String, double> doseByGymId;
}

double _tau(String gymMuscleId, double dose, double speedMultiplier) {
  final baseHours = kMuscleRecoveryHours[gymMuscleId] ?? 48.0;
  return (baseHours / 3.0) *
      (0.8 + 0.04 * dose).clamp(0.8, 1.5) *
      speedMultiplier;
}

/// Computes multi-set, relative-intensity-aware exponential-decay muscle
/// recovery across all 14 anatomical groups.
///
/// Shares [computeSessionMuscleStimulusByGymId] with the load heatmap so
/// volume synergy, 1RM relative load, warmup discounting (`0.15x`), and
/// TalktoFit biomechanical `muscle_shares` stay 100% consistent across both
/// views.
MuscleRecoverySnapshot computeMuscleRecovery({
  required Iterable<WorkoutSession> sessions,
  required Map<String, ExerciseTemplate> templatesById,
  int recoverySpeed = 1,
  DateTime? now,
  Map<String, double>? referenceOneRmByExercise,
  Map<String, TalktoFitExerciseMeta>? metaByClipId,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final evaluatedAt = (now ?? DateTime.now()).toUtc();
  final speedMultiplier =
      kRecoverySpeedMultipliers[recoverySpeed.clamp(0, 2)];

  final refOneRm =
      referenceOneRmByExercise ?? computeReferenceOneRmByExercise(sessions);

  final recentDoses = <_SessionMuscleDose>[];
  final fatigue = <String, double>{};

  for (final session in sessions) {
    if (!session.isCompleted) continue;
    final sessionTime = effectiveWorkoutTimestamp(session);
    final hours = evaluatedAt.difference(sessionTime).inMinutes / 60.0;
    if (hours < 0 || hours > kRecoveryLookbackHours) continue;

    final dose = computeSessionMuscleStimulusByGymId(
      session: session,
      templatesById: templatesById,
      referenceOneRmByExercise: refOneRm,
      metaByClipId: metaByClipId,
      legacyAliases: legacyAliases,
    );
    if (dose.isEmpty) continue;

    recentDoses.add(
      _SessionMuscleDose(sessionTime: sessionTime, doseByGymId: dose),
    );
    for (final entry in dose.entries) {
      fatigue[entry.key] =
          (fatigue[entry.key] ?? 0.0) +
          entry.value *
              math.exp(-hours / _tau(entry.key, entry.value, speedMultiplier));
    }
  }

  final recovery = <String, double>{
    for (final gymId in orderedGymManeMuscleIds)
      gymId: (1.0 - (fatigue[gymId] ?? 0.0) / kFullMuscleFatigue)
          .clamp(0.0, 1.0)
          .toDouble(),
  };

  final avg = recovery.isEmpty
      ? 1.0
      : recovery.values.reduce((a, b) => a + b) / recovery.length;
  final overallPercent = (avg * 100).round().clamp(0, 100);
  final stillRecovering = recovery.keys
      .where((id) => (recovery[id] ?? 1.0) < 0.8)
      .toList()
    ..sort((a, b) => (recovery[a] ?? 1.0).compareTo(recovery[b] ?? 1.0));

  return MuscleRecoverySnapshot._(
    recoveryByGymId: Map<String, double>.unmodifiable(recovery),
    fatigueByGymId: Map<String, double>.unmodifiable(fatigue),
    overallPercent: overallPercent,
    stillRecoveringIds: List<String>.unmodifiable(stillRecovering),
    evaluatedAt: evaluatedAt,
    recentDoses: recentDoses,
    speedMultiplier: speedMultiplier,
  );
}
