import '../../../core/models/domain_enums.dart';
import '../../../core/models/workout_session.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import 'one_rm_calculator.dart';

/// Returns the heaviest completed set for each canonical exercise ID in
/// kilograms.
///
/// PR is deliberately defined as absolute completed-set weight, rather than
/// an estimated one-repetition maximum, because the app stores no exercise
/// movement metadata and this rule is stable across units and backups.
Map<String, double> personalRecordsByExercise(
  Iterable<WorkoutSession> sessions, {
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final records = <String, double>{};
  for (final session in sessions) {
    for (final set in session.sets) {
      final weight = set.effectiveWeight;
      if (!set.completed || set.reps <= 0 || weight < 0) continue;
      final canonicalId = canonicalTalktoFitIdFor(
        set.exerciseId,
        aliases: legacyAliases,
      );
      final previous = records[canonicalId] ?? 0;
      if (weight > previous) records[canonicalId] = weight;
    }
  }
  return records;
}

/// Returns canonical exercise IDs in [session] that set a strictly heavier
/// completed weight than any set in [priorSessions].
Set<String> detectNewWeightPrs({
  required WorkoutSession session,
  required Iterable<WorkoutSession> priorSessions,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final priorRecords = personalRecordsByExercise(
    priorSessions,
    legacyAliases: legacyAliases,
  );
  final newPrs = <String>{};
  for (final set in session.sets) {
    final weight = set.effectiveWeight;
    if (!set.completed || set.reps <= 0 || weight <= 0) continue;
    final canonicalId = canonicalTalktoFitIdFor(
      set.exerciseId,
      aliases: legacyAliases,
    );
    final previous = priorRecords[canonicalId] ?? 0.0;
    if (weight > previous) {
      newPrs.add(canonicalId);
    }
  }
  return newPrs;
}

/// Returns canonical exercise IDs mapped to their [SessionOneRmEstimate] when
/// [session] strictly beats the peak historical composite 1RM in
/// [priorSessions].
Map<String, SessionOneRmEstimate> detectNewOneRmPrs({
  required WorkoutSession session,
  required Iterable<WorkoutSession> priorSessions,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final exerciseIds = <String>{
    for (final set in session.sets)
      if (set.completed &&
          set.setType != SetType.warmup &&
          set.effectiveWeight > 0 &&
          set.reps > 0)
        canonicalTalktoFitIdFor(set.exerciseId, aliases: legacyAliases),
  };

  final newPrs = <String, SessionOneRmEstimate>{};
  for (final exerciseId in exerciseIds) {
    final current = OneRmCalculator.estimateSession(
      session,
      exerciseId,
      legacyAliases: legacyAliases,
    );
    if (current == null) continue;
    final priorPeak =
        OneRmCalculator.summarizeExercise(
          priorSessions,
          exerciseId,
          legacyAliases: legacyAliases,
        )?.peak.compositeKg ??
        0.0;
    if (current.compositeKg > priorPeak) {
      newPrs[exerciseId] = current;
    }
  }
  return newPrs;
}
