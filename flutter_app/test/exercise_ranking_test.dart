import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/features/workout/application/exercise_ranking.dart';

void main() {
  final baseTime = DateTime(2026, 5, 1, 9, 0);

  ExerciseTemplate makeExercise(String id, String name) {
    return ExerciseTemplate(
      id: id,
      name: name,
      createdAt: baseTime,
      updatedAt: baseTime,
    );
  }

  ExerciseSet makeSet({
    required String id,
    required String exerciseId,
    bool completed = true,
    int setIndex = 0,
  }) {
    return ExerciseSet(
      id: id,
      exerciseId: exerciseId,
      setIndex: setIndex,
      reps: 10,
      weight: 60,
      completed: completed,
    );
  }

  WorkoutSession makeSession({
    required String id,
    required DateTime startedAt,
    required List<ExerciseSet> sets,
    String status = 'completed',
    DateTime? endedAt,
  }) {
    return WorkoutSession(
      id: id,
      startedAt: startedAt,
      endedAt:
          endedAt ??
          (status == 'completed'
              ? startedAt.add(const Duration(minutes: 40))
              : null),
      sets: sets,
      status: status,
    );
  }

  test(
    'counts only completed sessions with >=1 completed set and tracks latest startedAt',
    () {
      final sessions = [
        // Active session should be ignored even with completed sets.
        makeSession(
          id: 'active-1',
          startedAt: baseTime.add(const Duration(days: 10)),
          status: 'active',
          sets: [makeSet(id: 's1', exerciseId: 'bench', completed: true)],
        ),
        // Paused session should be ignored even with completed sets.
        makeSession(
          id: 'paused-1',
          startedAt: baseTime.add(const Duration(days: 9)),
          status: 'paused',
          sets: [makeSet(id: 's2', exerciseId: 'squat', completed: true)],
        ),
        // Completed session with only uncompleted sets for deadlift should not count.
        makeSession(
          id: 'done-uncompleted',
          startedAt: baseTime.add(const Duration(days: 5)),
          sets: [makeSet(id: 's3', exerciseId: 'deadlift', completed: false)],
        ),
        // Completed session with multiple completed sets for bench counts as 1 session.
        makeSession(
          id: 'done-1',
          startedAt: baseTime.add(const Duration(days: 2)),
          sets: [
            makeSet(id: 's4', exerciseId: 'bench', completed: true, setIndex: 0),
            makeSet(id: 's5', exerciseId: 'bench', completed: true, setIndex: 1),
            makeSet(
              id: 's6',
              exerciseId: 'bench',
              completed: false,
              setIndex: 2,
            ),
          ],
        ),
        // Earlier completed session for bench (out of order) should not overwrite latest startedAt.
        makeSession(
          id: 'done-2',
          startedAt: baseTime,
          sets: [makeSet(id: 's7', exerciseId: 'bench', completed: true)],
        ),
      ];

      final stats = computeExerciseUsageStats(sessions);

      expect(stats.keys, equals({'bench'}));
      expect(stats['bench']!.usageCount, 2);
      expect(
        stats['bench']!.lastUsedAt,
        baseTime.add(const Duration(days: 2)),
      );
      expect(stats['squat'], isNull);
      expect(stats['deadlift'], isNull);
    },
  );

  test(
    'counts only completed sessions with >=1 completed set and ranks pinned > usageCount > lastUsedAt',
    () {
      final exercises = [
        makeExercise('zeta', 'Zeta Curl'),
        makeExercise('alpha', 'Alpha Row'),
        makeExercise('bench', 'Bench Press'),
        makeExercise('squat', 'Squat'),
        makeExercise('ohp', 'Overhead Press'),
        makeExercise('pinned-unused', 'Pinned Unused'),
        makeExercise('pinned-used', 'Pinned Used'),
      ];

      final sessions = [
        // bench: 3 completed sessions, last used day 1
        makeSession(
          id: 'b1',
          startedAt: baseTime,
          sets: [makeSet(id: '1', exerciseId: 'bench')],
        ),
        makeSession(
          id: 'b2',
          startedAt: baseTime.add(const Duration(hours: 4)),
          sets: [makeSet(id: '2', exerciseId: 'bench')],
        ),
        makeSession(
          id: 'b3',
          startedAt: baseTime.add(const Duration(days: 1)),
          sets: [makeSet(id: '3', exerciseId: 'bench')],
        ),
        // squat: 2 completed sessions, last used day 3
        makeSession(
          id: 'q1',
          startedAt: baseTime,
          sets: [makeSet(id: '4', exerciseId: 'squat')],
        ),
        makeSession(
          id: 'q2',
          startedAt: baseTime.add(const Duration(days: 3)),
          sets: [makeSet(id: '5', exerciseId: 'squat')],
        ),
        // ohp: 2 completed sessions, last used day 6 (more recent than squat)
        makeSession(
          id: 'o1',
          startedAt: baseTime.add(const Duration(days: 2)),
          sets: [makeSet(id: '6', exerciseId: 'ohp')],
        ),
        makeSession(
          id: 'o2',
          startedAt: baseTime.add(const Duration(days: 6)),
          sets: [makeSet(id: '7', exerciseId: 'ohp')],
        ),
        // pinned-used: 1 completed session, last used day 4
        makeSession(
          id: 'p1',
          startedAt: baseTime.add(const Duration(days: 4)),
          sets: [makeSet(id: '8', exerciseId: 'pinned-used')],
        ),
        // uncompleted session for zeta should be ignored
        makeSession(
          id: 'z-active',
          startedAt: baseTime.add(const Duration(days: 8)),
          status: 'active',
          sets: [makeSet(id: '9', exerciseId: 'zeta')],
        ),
      ];

      final stats = computeExerciseUsageStats(sessions);
      final ranked = rankExercisesForSelection(
        exercises: exercises,
        pinnedIds: const {'pinned-unused', 'pinned-used'},
        stats: stats,
      );

      expect(
        ranked.map((e) => e.id).toList(),
        equals([
          'pinned-used', // pinned + usageCount 1
          'pinned-unused', // pinned + usageCount 0
          'bench', // unpinned + usageCount 3
          'ohp', // unpinned + usageCount 2, more recent (day 6)
          'squat', // unpinned + usageCount 2, older (day 3)
          'alpha', // unpinned + usageCount 0, name 'alpha row' < 'zeta curl'
          'zeta', // unpinned + usageCount 0
        ]),
      );
    },
  );
}
