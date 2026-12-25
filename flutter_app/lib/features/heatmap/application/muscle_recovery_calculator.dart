import 'dart:math' as math;

import '../../../core/models/exercise_set.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../domain/ironlog_muscle_mapping.dart';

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

/// Effective working-set fatigue dose corresponding to `0%` recovery.
const double kFullMuscleFatigue = 8.0;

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

double _epleyOneRm(ExerciseSet set) {
  final weight = set.effectiveWeight;
  if (weight <= 0 || set.reps <= 0) return 0;
  if (set.reps == 1) return weight;
  return weight * (1.0 + set.reps / 30.0);
}

double _setEffort(ExerciseSet set, double? topOneRm) {
  final volume = set.reps <= 0
      ? 1.0
      : (0.7 + 0.03 * set.reps).clamp(0.8, 1.2);
  final rm = _epleyOneRm(set);
  final load = topOneRm == null || topOneRm <= 0 || rm <= 0
      ? 1.0
      : (0.55 + 0.5 * (rm / topOneRm)).clamp(0.6, 1.1);
  return volume * load;
}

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

/// Computes GymMane's exact exponential-decay muscle recovery model across all
/// 14 anatomical groups.
MuscleRecoverySnapshot computeMuscleRecovery({
  required Iterable<WorkoutSession> sessions,
  required Map<String, ExerciseTemplate> templatesById,
  int recoverySpeed = 1,
  DateTime? now,
}) {
  final evaluatedAt = (now ?? DateTime.now()).toUtc();
  final speedMultiplier =
      kRecoverySpeedMultipliers[recoverySpeed.clamp(0, 2)];

  // 1) Historical top Epley 1RM per exercise across completed sets.
  final topOneRmByExercise = <String, double>{};
  for (final session in sessions) {
    if (!session.isCompleted) continue;
    for (final set in session.sets) {
      if (!set.completed) continue;
      final rm = _epleyOneRm(set);
      if (rm > (topOneRmByExercise[set.exerciseId] ?? 0)) {
        topOneRmByExercise[set.exerciseId] = rm;
      }
    }
  }

  // 2) Session doses within the 8-day lookback horizon.
  final recentDoses = <_SessionMuscleDose>[];
  final fatigue = <String, double>{};

  for (final session in sessions) {
    if (!session.isCompleted) continue;
    final sessionTime = effectiveWorkoutTimestamp(session);
    final hours = evaluatedAt.difference(sessionTime).inMinutes / 60.0;
    if (hours < 0 || hours > kRecoveryLookbackHours) continue;

    final dose = <String, double>{};
    for (final set in session.sets) {
      if (!set.completed) continue;
      final template = templatesById[set.exerciseId];
      if (template == null || template.targetMuscleIds.isEmpty) continue;

      final mapped = <String>[];
      for (final rawId in template.targetMuscleIds) {
        final gymId = toGymManeMuscleId(rawId);
        if (gymId != null && !mapped.contains(gymId)) {
          mapped.add(gymId);
        }
      }
      if (mapped.isEmpty) continue;

      final effort = _setEffort(set, topOneRmByExercise[set.exerciseId]);
      if (effort <= 0) continue;

      final primary = mapped.first;
      dose[primary] = (dose[primary] ?? 0.0) + effort;
      for (var i = 1; i < mapped.length; i++) {
        final secondary = mapped[i];
        dose[secondary] = (dose[secondary] ?? 0.0) + effort * 0.5;
      }
    }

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
