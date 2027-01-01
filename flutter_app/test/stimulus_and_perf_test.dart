import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/providers/derived_analytics_providers.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/features/analytics/domain/one_rm_calculator.dart';
import 'package:ironlog/features/analytics/domain/personal_records.dart';
import 'package:ironlog/features/analytics/domain/workout_history_filter.dart';
import 'package:ironlog/features/exercises/data/exercise_catalog.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/heatmap/application/muscle_load_aggregator.dart';
import 'package:ironlog/features/heatmap/application/muscle_recovery_calculator.dart';
import 'package:ironlog/features/heatmap/application/muscle_stimulus_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime.utc(2026, 12, 25, 12, 0);
  final bench = ExerciseTemplate(
    id: 'talktofit:barbell-bench-press',
    name: 'Barbell Bench Press',
    bodyPart: 'chest',
    equipment: 'barbell',
    targetMuscleIds: const ['pectorals', 'triceps', 'deltoids'],
    mediaGifPath: 'talktofit:barbell-bench-press',
    createdAt: now,
    updatedAt: now,
  );

  group('Unified MuscleStimulusEngine (multi-set volume, warmup, shares)', () {
    test(
      '5x12@80kg produces non-linearly greater stimulus (>5x single set) and deeper fatigue than 1x12@80kg',
      () {
        final oneSetSession = WorkoutSession(
          id: 's-1x12',
          startedAt: now.subtract(const Duration(hours: 2)),
          endedAt: now.subtract(const Duration(hours: 1)),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'a1',
              exerciseId: 'talktofit:barbell-bench-press',
              setIndex: 0,
              reps: 12,
              weight: 80,
              completed: true,
            ),
          ],
        );
        final fiveSetSession = WorkoutSession(
          id: 's-5x12',
          startedAt: now.subtract(const Duration(hours: 2)),
          endedAt: now.subtract(const Duration(hours: 1)),
          status: 'completed',
          sets: [
            for (var i = 0; i < 5; i++)
              ExerciseSet(
                id: 'b$i',
                exerciseId: 'talktofit:barbell-bench-press',
                setIndex: i,
                reps: 12,
                weight: 80,
                completed: true,
              ),
          ],
        );

        final refOneRm = {'talktofit:barbell-bench-press': 115.0};
        final templatesById = {bench.id: bench};

        final stim1 = computeSessionMuscleStimulusByGymId(
          session: oneSetSession,
          templatesById: templatesById,
          referenceOneRmByExercise: refOneRm,
          metaByClipId: const {},
        );
        final stim5 = computeSessionMuscleStimulusByGymId(
          session: fiveSetSession,
          templatesById: templatesById,
          referenceOneRmByExercise: refOneRm,
          metaByClipId: const {},
        );

        // Multi-set volume synergy: 5x12 > 5.0 * (1x12)
        expect(stim5['chest']!, greaterThan(stim1['chest']! * 5.0));

        final rec1 = computeMuscleRecovery(
          sessions: [oneSetSession],
          templatesById: templatesById,
          referenceOneRmByExercise: refOneRm,
          now: now,
          metaByClipId: const {},
        );
        final rec5 = computeMuscleRecovery(
          sessions: [fiveSetSession],
          templatesById: templatesById,
          referenceOneRmByExercise: refOneRm,
          now: now,
          metaByClipId: const {},
        );
        expect(rec5.recoveryOf('chest'), lessThan(rec1.recoveryOf('chest')));
      },
    );

    test(
      'warmup sets apply 0.15x low factor while drop/failure sets score higher than working sets',
      () {
        WorkoutSession makeSession(String id, SetType type) => WorkoutSession(
          id: id,
          startedAt: now.subtract(const Duration(hours: 1)),
          endedAt: now,
          status: 'completed',
          sets: [
            ExerciseSet(
              id: 's-$id',
              exerciseId: bench.id,
              setIndex: 0,
              reps: 10,
              weight: 80,
              setType: type,
              completed: true,
            ),
          ],
        );

        final refOneRm = {bench.id: 110.0};
        final templatesById = {bench.id: bench};

        double chestStim(SetType type) => computeSessionMuscleStimulusByGymId(
          session: makeSession(type.name, type),
          templatesById: templatesById,
          referenceOneRmByExercise: refOneRm,
          metaByClipId: const {},
        )['chest']!;

        final warmup = chestStim(SetType.warmup);
        final working = chestStim(SetType.working);
        final drop = chestStim(SetType.drop);
        final failure = chestStim(SetType.failure);

        expect(warmup, closeTo(working * kWarmupSetStimulusFactor, 1e-6));
        expect(drop, greaterThan(working));
        expect(failure, greaterThan(drop));
      },
    );

    test(
      'uses real TalktoFit biomechanical muscle_shares and respects minBaselineFloor',
      () async {
        final dataset = await const ExerciseDatasetLoader().load();
        final squat = dataset.firstWhere(
          (e) => e.id == 'talktofit:barbell-squat',
        );
        final meta = talktofitExerciseMetaByClipId['barbell-squat'];
        expect(meta, isNotNull);
        expect(meta!.muscleShares['quads'], 1.0);
        expect(meta.muscleShares['glutes'], 0.9);
        expect(meta.muscleShares['hamstrings'], 0.35);

        final singleSetSquat = WorkoutSession(
          id: 'squat-1',
          startedAt: now.subtract(const Duration(hours: 2)),
          endedAt: now.subtract(const Duration(hours: 1)),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'sq-1',
              exerciseId: 'talktofit:barbell-squat',
              setIndex: 0,
              reps: 8,
              weight: 100,
              completed: true,
            ),
          ],
        );

        // Single-session (no floor): normalized relative to peak muscle share
        final unfloored = aggregateMuscleScores(
          sessions: [singleSetSquat],
          templates: [squat],
        );
        expect(unfloored['quadriceps'], 1.0);
        expect(unfloored['glutes'], closeTo(0.9, 0.02));
        expect(unfloored['hamstrings'], closeTo(0.35, 0.02));

        // 7-day window with physiological floor: 1 single set must NOT glow 100% red!
        final floored = aggregateMuscleScores(
          sessions: [singleSetSquat],
          templates: [squat],
          minBaselineFloor: 6.0,
        );
        expect(floored['quadriceps']!, lessThan(0.35));
      },
    );
  });

  group('Performance optimizations (single-pass 1RM & optimistic notifiers)', () {
    test(
      'computeAllExerciseOneRmSummaries matches OneRmCalculator.summarizeExercise identically',
      () {
        final sessions = [
          WorkoutSession(
            id: 's1',
            startedAt: now.subtract(const Duration(days: 5)),
            endedAt: now.subtract(const Duration(days: 5)),
            status: 'completed',
            sets: const [
              ExerciseSet(
                id: '1',
                exerciseId: 'ex-a',
                setIndex: 0,
                reps: 10,
                weight: 80,
                completed: true,
              ),
              ExerciseSet(
                id: '2',
                exerciseId: 'ex-b',
                setIndex: 0,
                reps: 5,
                weight: 120,
                completed: true,
              ),
            ],
          ),
          WorkoutSession(
            id: 's2',
            startedAt: now.subtract(const Duration(days: 2)),
            endedAt: now.subtract(const Duration(days: 2)),
            status: 'completed',
            sets: const [
              ExerciseSet(
                id: '3',
                exerciseId: 'ex-a',
                setIndex: 0,
                reps: 10,
                weight: 85,
                completed: true,
              ),
              ExerciseSet(
                id: '4',
                exerciseId: 'ex-a',
                setIndex: 1,
                reps: 10,
                weight: 85,
                completed: true,
              ),
            ],
          ),
        ];

        final batched = computeAllExerciseOneRmSummaries(sessions);
        expect(batched.keys, containsAll(['ex-a', 'ex-b']));

        for (final id in ['ex-a', 'ex-b']) {
          final direct = OneRmCalculator.summarizeExercise(sessions, id)!;
          final fromBatch = batched[id]!;
          expect(fromBatch.peak.compositeKg, closeTo(direct.peak.compositeKg, 1e-9));
          expect(fromBatch.latest.compositeKg, closeTo(direct.latest.compositeKg, 1e-9));
          expect(fromBatch.history.length, direct.history.length);
        }
      },
    );

    test(
      'WorkoutSessionsNotifier updates in-memory cleanly without flashing AsyncLoading',
      () async {
        final repos = FitnessRepositories.inMemory();
        final container = ProviderContainer(
          overrides: [fitnessRepositoriesProvider.overrideWithValue(repos)],
        );
        addTearDown(container.dispose);

        await container.read(workoutSessionsProvider.future);
        var sawLoading = false;
        container.listen(workoutSessionsProvider, (_, next) {
          if (next.isLoading) sawLoading = true;
        });

        final s = WorkoutSession(
          id: 'opt-1',
          startedAt: now,
          endedAt: now.add(const Duration(minutes: 30)),
          status: 'completed',
        );
        await container.read(workoutSessionsProvider.notifier).save(s);
        expect(sawLoading, isFalse);
        expect(container.read(workoutSessionsProvider).requireValue, [s]);

        await container.read(workoutSessionsProvider.notifier).delete('opt-1');
        expect(sawLoading, isFalse);
        expect(container.read(workoutSessionsProvider).requireValue, isEmpty);
      },
    );

    test(
      '1RM summaries, PRs, and reference 1RM merge legacy 2026 IDs with TalktoFit 2027 IDs',
      () {
        const aliases = <String, LegacyExerciseAlias>{
          'exercise-dataset:0025': LegacyExerciseAlias(
            legacyId: 'exercise-dataset:0025',
            talktofitId: 'barbell-bench-press',
            name: 'barbell bench press',
            nameZh: '杠铃卧推',
            targetMuscles: ['pectorals'],
          ),
        };
        final session2026 = WorkoutSession(
          id: 's-2026',
          startedAt: DateTime.utc(2026, 12, 24, 18),
          endedAt: DateTime.utc(2026, 12, 24, 19),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'b26-1',
              exerciseId: 'exercise-dataset:0025',
              setIndex: 0,
              reps: 5,
              weight: 90,
              completed: true,
            ),
          ],
        );
        final session2027 = WorkoutSession(
          id: 's-2027',
          startedAt: DateTime.utc(2027, 1, 1, 14),
          endedAt: DateTime.utc(2027, 1, 1, 15),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'b27-1',
              exerciseId: 'talktofit:barbell-bench-press',
              setIndex: 0,
              reps: 5,
              weight: 95,
              completed: true,
            ),
          ],
        );

        final summaries = computeAllExerciseOneRmSummaries(
          [session2026, session2027],
          legacyAliases: aliases,
        );
        expect(summaries.keys, ['talktofit:barbell-bench-press']);
        final merged = summaries['talktofit:barbell-bench-press']!;
        expect(merged.history, hasLength(2));
        expect(merged.history.first.sessionId, 's-2026');
        expect(merged.history.last.sessionId, 's-2027');

        final direct = OneRmCalculator.summarizeExercise(
          [session2026, session2027],
          'talktofit:barbell-bench-press',
          legacyAliases: aliases,
        )!;
        expect(direct.history, hasLength(2));
        expect(direct.exerciseId, 'talktofit:barbell-bench-press');

        final prs = personalRecordsByExercise(
          [session2026, session2027],
          legacyAliases: aliases,
        );
        expect(prs, {'talktofit:barbell-bench-press': 95});

        final newWeightPrs = detectNewWeightPrs(
          session: session2027,
          priorSessions: [session2026],
          legacyAliases: aliases,
        );
        expect(newWeightPrs, {'talktofit:barbell-bench-press'});

        final newOneRmPrs = detectNewOneRmPrs(
          session: session2027,
          priorSessions: [session2026],
          legacyAliases: aliases,
        );
        expect(newOneRmPrs.keys, ['talktofit:barbell-bench-press']);

        final refOneRm = computeReferenceOneRmByExercise(
          [session2026, session2027],
          legacyAliases: aliases,
        );
        expect(refOneRm.keys, ['talktofit:barbell-bench-press']);
        expect(
          refOneRm['talktofit:barbell-bench-press'],
          closeTo(merged.peak.compositeKg, 1e-9),
        );

        final filteredByCanonical = filterWorkoutSessions(
          sessions: [session2026, session2027],
          templates: [bench],
          actionId: 'talktofit:barbell-bench-press',
          legacyAliases: aliases,
        );
        expect(filteredByCanonical, hasLength(2));

        final pinned = canonicalPinnedIds(
          const ['exercise-dataset:0025'],
          aliases: aliases,
        );
        expect(pinned, contains('talktofit:barbell-bench-press'));
      },
    );
  });
}
