// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/features/exercises/data/exercise_catalog.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/exercises/presentation/exercise_localization.dart';
import 'package:ironlog/features/exercises/presentation/talktofit_player_widget.dart';
import 'package:ironlog/features/heatmap/application/muscle_recovery_calculator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'computeMuscleRecovery mirrors GymMane decay, primary/secondary weights, and speed multipliers',
    () {
      final now = DateTime.utc(2026, 12, 25, 12, 0);
      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'Barbell Bench Press',
        targetMuscleIds: const ['pectorals', 'triceps', 'deltoids'],
        createdAt: now,
        updatedAt: now,
      );
      final templatesById = {bench.id: bench};

      // Heavy recent chest session 2 hours ago (6 completed sets x 10 reps)
      final recentSession = WorkoutSession(
        id: 'recent-chest',
        startedAt: now.subtract(const Duration(hours: 3)),
        endedAt: now.subtract(const Duration(hours: 2)),
        status: 'completed',
        sets: [
          for (var i = 0; i < 6; i++)
            ExerciseSet(
              id: 's-$i',
              exerciseId: bench.id,
              setIndex: i,
              reps: 10,
              weight: 100,
              completed: true,
            ),
        ],
      );

      final normal = computeMuscleRecovery(
        sessions: [recentSession],
        templatesById: templatesById,
        recoverySpeed: 1,
        now: now,
      );
      final fast = computeMuscleRecovery(
        sessions: [recentSession],
        templatesById: templatesById,
        recoverySpeed: 0,
        now: now,
      );
      final slow = computeMuscleRecovery(
        sessions: [recentSession],
        templatesById: templatesById,
        recoverySpeed: 2,
        now: now,
      );

      // Chest (primary) is significantly fatigued; triceps (secondary 0.5x) less fatigued; quads untouched (100%)
      expect(normal.recoveryOf('chest'), lessThan(0.5));
      expect(normal.recoveryOf('triceps'), greaterThan(normal.recoveryOf('chest')));
      expect(normal.recoveryOf('quads'), 1.0);
      expect(normal.stillRecoveringIds, contains('chest'));
      expect(normal.overallPercent, lessThan(100));

      // Hours projection until 50% and 80% ready
      final toHalf = normal.hoursUntilHalf('chest');
      final toReady = normal.hoursUntilReady('chest');
      expect(toHalf, isNotNull);
      expect(toReady, isNotNull);
      expect(toReady!, greaterThan(toHalf!));

      // Speed multipliers: fast recovers sooner than normal, slow takes longer
      expect(fast.hoursUntilReady('chest')!, lessThan(toReady));
      expect(slow.hoursUntilReady('chest')!, greaterThan(toReady));
    },
  );

  test(
    'ExerciseDatasetLoader loads 680 TalktoFit exercises with mistakes and legacy alias resolution',
    () async {
      final exercises = await const ExerciseDatasetLoader().load();
      expect(exercises, hasLength(680));

      final bench = exercises.firstWhere(
        (e) => e.id == 'talktofit:barbell-bench-press',
      );
      expect(bench.targetMuscleIds, contains('pectorals'));
      expect(extractTalktoFitClipId(bench), 'barbell-bench-press');

      final meta = talktofitExerciseMetaByClipId['barbell-bench-press'];
      expect(meta, isNotNull);
      expect(meta!.mistakes, isNotEmpty);
      expect(meta.mistakes.first.labelZh, isNotEmpty);

      // Legacy alias resolution preserves old exercise-dataset:0025 logs
      final lookup = buildExerciseLookup(
        datasetTemplates: exercises,
        savedTemplates: const [],
      );
      final legacyBench = lookup['exercise-dataset:0025'];
      expect(legacyBench, isNotNull);
      expect(legacyBench!.targetMuscleIds, contains('pectorals'));
      expect(
        extractTalktoFitClipId(
          legacyBench,
          legacyAliases: legacyExerciseAliases,
        ),
        'barbell-bench-press',
      );

      // Fixed pulldown alias: exercise-dataset:2616 -> narrow-pulldown
      final legacyVBar = lookup['exercise-dataset:2616'];
      expect(legacyVBar, isNotNull);
      expect(
        extractTalktoFitClipId(
          legacyVBar!,
          legacyAliases: legacyExerciseAliases,
        ),
        'narrow-pulldown',
      );

      // Browsable catalog excludes retired exercise-dataset:* leftovers saved in
      // Hive while preserving genuine custom exercises.
      final customEx = ExerciseTemplate(
        id: 'custom-cn-1',
        name: '史密斯上踢',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      final browsable = mergeBrowsableExercises(
        dataset: exercises,
        saved: [legacyVBar, legacyBench, customEx],
      );
      expect(
        browsable.any((e) => e.id.startsWith('exercise-dataset:')),
        isFalse,
      );
      expect(browsable.any((e) => e.id == 'custom-cn-1'), isTrue);
      expect(browsable.any((e) => e.id == 'talktofit:narrow-pulldown'), isTrue);

      // Saved library canonicalizes retired legacy IDs into 3D TalktoFit cards.
      final canonicalLib = canonicalizeLibraryExercises(
        dataset: exercises,
        saved: [legacyVBar, customEx],
      );
      expect(
        canonicalLib.map((e) => e.id),
        containsAll(['talktofit:narrow-pulldown', 'custom-cn-1']),
      );
      expect(
        canonicalLib.any((e) => e.id.startsWith('exercise-dataset:')),
        isFalse,
      );

      // Unlocalized imported cardio/strength duplicates fold into 3D TalktoFit exercises.
      final rowingCustom = ExerciseTemplate(
        id: 'custom-rowing-machine',
        name: 'Rowing Machine',
        category: 'cardio',
        bodyPart: 'cardio',
        equipment: 'leverage machine',
        targetMuscleIds: const ['lats', 'quadriceps'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      final cyclingCustom = ExerciseTemplate(
        id: 'custom-outdoor-cycling',
        name: 'Outdoor Cycling',
        category: 'cardio',
        bodyPart: 'cardio',
        equipment: 'stationary bike',
        targetMuscleIds: const ['quadriceps', 'hamstrings'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      expect(
        canonicalTalktoFitIdFor('custom-rowing-machine'),
        'talktofit:steady-state-rowing-machine',
      );
      expect(
        canonicalTalktoFitIdFor('custom-outdoor-cycling'),
        'talktofit:steady-state-ride',
      );
      expect(
        talktofitThumbAssetPath(
          rowingCustom,
          legacyAliases: legacyExerciseAliases,
        ),
        'assets/exercises/thumbs/steady-state-rowing-machine.webp',
      );
      expect(
        talktofitThumbAssetPath(
          cyclingCustom,
          legacyAliases: legacyExerciseAliases,
        ),
        'assets/exercises/thumbs/steady-state-ride.webp',
      );
      expect(localizedExerciseName('Rowing Machine'), '划船机');
      expect(localizedExerciseName('Outdoor Cycling'), '户外骑行');
      expect(localizedMuscleName('rear_deltoids'), '后三角肌');

      final mergedWithCardio = mergeBrowsableExercises(
        dataset: exercises,
        saved: [rowingCustom, cyclingCustom, customEx],
      );
      expect(
        mergedWithCardio.any((e) => e.id == 'custom-rowing-machine'),
        isFalse,
      );
      expect(
        mergedWithCardio.any((e) => e.id == 'custom-outdoor-cycling'),
        isFalse,
      );
      expect(mergedWithCardio.any((e) => e.id == 'custom-cn-1'), isTrue);
    },
  );

  testWidgets(
    'TalktoFitPlayerWidget switches playback, speed, sex, and common mistakes comparison',
    (tester) async {
      final now = DateTime.utc(2026, 12, 25);
      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'Barbell Bench Press',
        targetMuscleIds: const ['pectorals', 'triceps'],
        mediaGifPath: 'talktofit:barbell-bench-press',
        createdAt: now,
        updatedAt: now,
      );
      const mistakes = [
        TalktoFitMistake(
          id: 'flare',
          region: 'elbows',
          label: 'Elbows flare out',
          labelZh: '手肘过度外展',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TalktoFitPlayerWidget(
                exercise: bench,
                clipId: 'barbell-bench-press',
                initialSex: 'male',
                heatmapTone: 'ember',
                mistakes: mistakes,
                enableNativePlatformView: false,
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('talktofit-3d-stage')), findsOneWidget);
      expect(find.text('1.0×'), findsOneWidget);
      expect(find.text('男模'), findsOneWidget);
      expect(find.text('手肘过度外展'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ttf-speed-toggle')));
      await tester.pump();
      expect(find.text('0.5×'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ttf-sex-toggle')));
      await tester.pump();
      expect(find.text('女模'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('ttf-mistake-flare')));
      await tester.pump();
      expect(find.text('错误姿势：手肘过度外展'), findsOneWidget);
      expect(find.text('切到正确对照'), findsOneWidget);

      await tester.tap(find.byKey(const Key('ttf-wrong-good-toggle')));
      await tester.pump();
      expect(find.text('正确对照：手肘过度外展'), findsOneWidget);
      expect(find.text('切回错误示范'), findsOneWidget);
    },
  );
}
