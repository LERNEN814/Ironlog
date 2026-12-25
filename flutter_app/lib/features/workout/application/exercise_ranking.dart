import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';

/// Aggregated historical usage statistics for a single exercise.
class ExerciseUsageStats {
  const ExerciseUsageStats({required this.usageCount, this.lastUsedAt});

  /// Number of distinct completed workout sessions containing at least one
  /// completed set for this exercise.
  final int usageCount;

  /// Latest `startedAt` timestamp among qualifying completed sessions.
  final DateTime? lastUsedAt;

  @override
  bool operator ==(Object other) =>
      other is ExerciseUsageStats &&
      other.usageCount == usageCount &&
      other.lastUsedAt == lastUsedAt;

  @override
  int get hashCode => Object.hash(usageCount, lastUsedAt);

  @override
  String toString() =>
      'ExerciseUsageStats(usageCount: $usageCount, lastUsedAt: $lastUsedAt)';
}

/// Computes per-exercise usage frequency and recency from workout history.
///
/// Only [WorkoutSession.isCompleted] sessions containing at least one
/// completed set for an exercise are counted (distinct sessions per exercise,
/// taking the latest `session.startedAt`). Historical usage logged under a
/// retired `exercise-dataset:*` ID is also credited to its canonical
/// `talktofit:<clipId>` exercise so frequently used movements stay at the top
/// of the 3D catalog.
Map<String, ExerciseUsageStats> computeExerciseUsageStats(
  Iterable<WorkoutSession> sessions, {
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final counts = <String, int>{};
  final latestDates = <String, DateTime>{};

  for (final session in sessions) {
    if (!session.isCompleted) continue;

    final sessionExercises = <String>{};
    for (final set in session.sets) {
      final id = set.exerciseId.trim();
      if (set.completed && id.isNotEmpty) {
        sessionExercises.add(id);
        final canonical = canonicalTalktoFitIdFor(id, aliases: legacyAliases);
        if (canonical != id) {
          sessionExercises.add(canonical);
        }
      }
    }

    for (final exerciseId in sessionExercises) {
      counts[exerciseId] = (counts[exerciseId] ?? 0) + 1;
      final previousLatest = latestDates[exerciseId];
      if (previousLatest == null || session.startedAt.isAfter(previousLatest)) {
        latestDates[exerciseId] = session.startedAt;
      }
    }
  }

  return {
    for (final entry in counts.entries)
      entry.key: ExerciseUsageStats(
        usageCount: entry.value,
        lastUsedAt: latestDates[entry.key],
      ),
  };
}

/// Ranks exercises for selection sheets and workout setup.
///
/// Sort precedence:
/// 1. `pinnedIds.contains(e.id)` (`true` first, including canonicalized legacy pins)
/// 2. `usageCount` descending
/// 3. `lastUsedAt` most recent first
/// 4. `e.name.toLowerCase()` ascending (with `e.id` as final tie-breaker)
List<ExerciseTemplate> rankExercisesForSelection({
  required Iterable<ExerciseTemplate> exercises,
  required Set<String> pinnedIds,
  required Map<String, ExerciseUsageStats> stats,
  Map<String, LegacyExerciseAlias>? legacyAliases,
}) {
  final effectivePinned = <String>{
    ...pinnedIds,
    for (final id in pinnedIds)
      canonicalTalktoFitIdFor(id, aliases: legacyAliases),
  };
  final sorted = exercises.toList(growable: true);
  sorted.sort((a, b) {
    final aPinned = effectivePinned.contains(a.id);
    final bPinned = effectivePinned.contains(b.id);
    if (aPinned != bPinned) {
      return aPinned ? -1 : 1;
    }

    final aStats = stats[a.id];
    final bStats = stats[b.id];
    final aCount = aStats?.usageCount ?? 0;
    final bCount = bStats?.usageCount ?? 0;
    if (aCount != bCount) {
      return bCount.compareTo(aCount);
    }

    final aLastUsed = aStats?.lastUsedAt;
    final bLastUsed = bStats?.lastUsedAt;
    if (aLastUsed != null && bLastUsed != null) {
      final dateCmp = bLastUsed.compareTo(aLastUsed);
      if (dateCmp != 0) return dateCmp;
    } else if (aLastUsed != bLastUsed) {
      return aLastUsed != null ? -1 : 1;
    }

    final nameCmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (nameCmp != 0) return nameCmp;
    return a.id.compareTo(b.id);
  });
  return sorted;
}
