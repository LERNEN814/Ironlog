import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/analytics/domain/one_rm_calculator.dart';
import '../../features/exercises/data/exercise_catalog.dart';
import '../../features/exercises/data/exercise_dataset_loader.dart';
import '../../features/heatmap/application/muscle_recovery_calculator.dart';
import '../../features/workout/application/exercise_ranking.dart';
import '../models/domain_enums.dart';
import '../models/exercise_template.dart';
import '../models/workout_session.dart';
import 'repository_providers.dart';
import 'settings_providers.dart';

/// Cached exercise lookup table (`legacy aliases + 680 3D dataset + user saved`)
/// rebuilt only when dataset or saved templates change.
final exerciseLookupProvider = Provider<Map<String, ExerciseTemplate>>((ref) {
  final dataset =
      ref.watch(exerciseDatasetProvider).valueOrNull ??
      const <ExerciseTemplate>[];
  final saved =
      ref.watch(exerciseTemplatesProvider).valueOrNull ??
      const <ExerciseTemplate>[];
  return Map<String, ExerciseTemplate>.unmodifiable(
    buildExerciseLookup(datasetTemplates: dataset, savedTemplates: saved),
  );
});

/// Cached per-exercise usage frequency & recency stats rebuilt only when
/// [workoutSessionsProvider] changes.
final exerciseUsageStatsProvider = Provider<Map<String, ExerciseUsageStats>>((
  ref,
) {
  ref.watch(exerciseDatasetProvider.select((s) => s.hasValue));
  final sessions =
      ref.watch(workoutSessionsProvider).valueOrNull ??
      const <WorkoutSession>[];
  return Map<String, ExerciseUsageStats>.unmodifiable(
    computeExerciseUsageStats(sessions),
  );
});

/// Single-pass O(sessions) all-time 1RM summaries keyed by canonical
/// `exerciseId` (merging retired `exercise-dataset:*` and aliased legacy IDs
/// into their `talktofit:*` equivalent).
///
/// Replaces O(680 * sessions) per-build loops in `OneRmSection` and supplies
/// exact multi-formula volume-aware 1RM references to both load & recovery
/// heatmaps at near-zero marginal cost.
final allTimeOneRmSummariesProvider =
    Provider<Map<String, ExerciseOneRmSummary>>((ref) {
      ref.watch(exerciseDatasetProvider.select((s) => s.hasValue));
      final sessions =
          ref.watch(workoutSessionsProvider).valueOrNull ??
          const <WorkoutSession>[];
      return computeAllExerciseOneRmSummaries(sessions);
    });

/// Pure single-pass O(sessions) 1RM summary builder for all exercises present
/// in completed [sessions], keyed by canonical TalktoFit ID when an alias
/// exists.
Map<String, ExerciseOneRmSummary> computeAllExerciseOneRmSummaries(
  Iterable<WorkoutSession> sessions, {
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final completed = sessions.where((s) => s.isCompleted).toList()
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  if (completed.isEmpty) return const <String, ExerciseOneRmSummary>{};

  final historyByExercise = <String, List<SessionOneRmEstimate>>{};
  for (final session in completed) {
    final idsInSession = <String>{};
    for (final set in session.sets) {
      if (set.completed &&
          set.setType != SetType.warmup &&
          set.effectiveWeight > 0 &&
          set.reps > 0) {
        idsInSession.add(
          canonicalTalktoFitIdFor(set.exerciseId, aliases: legacyAliases),
        );
      }
    }
    for (final exerciseId in idsInSession) {
      final estimate = OneRmCalculator.estimateSession(
        session,
        exerciseId,
        legacyAliases: legacyAliases,
      );
      if (estimate != null) {
        historyByExercise.putIfAbsent(exerciseId, () => []).add(estimate);
      }
    }
  }

  final summaries = <String, ExerciseOneRmSummary>{};
  for (final entry in historyByExercise.entries) {
    final history = entry.value;
    var peak = history.first;
    for (var i = 1; i < history.length; i++) {
      if (history[i].compositeKg > peak.compositeKg) {
        peak = history[i];
      }
    }
    summaries[entry.key] = ExerciseOneRmSummary(
      exerciseId: entry.key,
      peak: peak,
      latest: history.last,
      history: List<SessionOneRmEstimate>.unmodifiable(history),
    );
  }
  return Map<String, ExerciseOneRmSummary>.unmodifiable(summaries);
}

/// Cached reference peak 1RM (`compositeKg`) per exercise derived directly from
/// [allTimeOneRmSummariesProvider].
final referenceOneRmByExerciseProvider = Provider<Map<String, double>>((ref) {
  final summaries = ref.watch(allTimeOneRmSummariesProvider);
  return Map<String, double>.unmodifiable({
    for (final entry in summaries.entries)
      entry.key: entry.value.peak.compositeKg,
  });
});

/// Cached muscle recovery snapshot recomputed only when sessions, templates,
/// 1RM baselines, or `recoverySpeed` change (never on muscle taps or unrelated
/// setting edits).
final muscleRecoverySnapshotProvider = Provider<MuscleRecoverySnapshot>((ref) {
  final sessions =
      ref.watch(workoutSessionsProvider).valueOrNull ??
      const <WorkoutSession>[];
  final templatesById = ref.watch(exerciseLookupProvider);
  final refOneRm = ref.watch(referenceOneRmByExerciseProvider);
  final recoverySpeed = ref.watch(
    appSettingsProvider.select((s) => s.valueOrNull?.recoverySpeed ?? 1),
  );
  return computeMuscleRecovery(
    sessions: sessions,
    templatesById: templatesById,
    recoverySpeed: recoverySpeed,
    referenceOneRmByExercise: refOneRm,
  );
});
