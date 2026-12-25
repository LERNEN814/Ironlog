// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_routine_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/ui/motion/bouncy_dialog.dart';
import 'package:ironlog/core/ui/motion/chromatic_bloom_text.dart';
import 'package:ironlog/core/ui/motion/glide_option_selector.dart';
import 'package:ironlog/core/ui/motion/pressable_scale.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/heatmap/application/muscle_load_aggregator.dart';
import 'package:ironlog/features/heatmap/application/muscle_recovery_calculator.dart';
import 'package:ironlog/features/workout/presentation/active_workout_page.dart';

void main() {
  group('Heatmap date binding & self-healing recovery', () {
    final now = DateTime.utc(2026, 12, 25, 10, 30);
    final bench = ExerciseTemplate(
      id: 'talktofit:barbell-bench-press',
      name: 'barbell bench press',
      bodyPart: 'chest',
      equipment: 'barbell',
      targetMuscleIds: const ['pectorals', 'triceps'],
      createdAt: now,
      updatedAt: now,
    );

    test(
      'historical session with endedAt corrupted to today still decays from startedAt',
      () {
        final fourDaysAgo = now.subtract(const Duration(days: 4));
        final corruptedSession = WorkoutSession(
          id: 'chest-4d-ago',
          startedAt: fourDaysAgo,
          // Simulates an old workout whose endedAt was mistakenly stamped to now
          endedAt: now,
          status: 'completed',
          sets: [
            for (var i = 0; i < 12; i++)
              ExerciseSet(
                id: 's-$i',
                exerciseId: bench.id,
                setIndex: i,
                reps: 10,
                weight: 80,
                completed: true,
              ),
          ],
        );

        expect(effectiveWorkoutTimestamp(corruptedSession), fourDaysAgo);

        final snapshot = computeMuscleRecovery(
          sessions: [corruptedSession],
          templatesById: {bench.id: bench},
          now: now,
        );
        // 96 hours after chest workout -> well recovered (> 90%), NEVER 0%!
        expect(snapshot.recoveryOf('chest'), greaterThan(0.90));
      },
    );

    test(
      'backfilled workout from 10 days ago is excluded from 7-day load window even if endedAt is recent',
      () {
        final tenDaysAgo = DateTime(2026, 12, 15, 18, 0);
        final oldSession = WorkoutSession(
          id: 'chest-10d-ago',
          startedAt: tenDaysAgo.toUtc(),
          endedAt: now,
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 's-1',
              exerciseId: 'talktofit:barbell-bench-press',
              setIndex: 0,
              reps: 10,
              weight: 100,
              completed: true,
            ),
          ],
        );

        final scores = aggregateMuscleScores(
          sessions: [oldSession],
          templates: [bench],
          rangeStart: DateTime(2026, 12, 19),
          rangeEnd: DateTime(2026, 12, 25),
        );
        expect(scores, isEmpty);
      },
    );

    testWidgets(
      'editing a historical session with null endedAt preserves its original date instead of stamping now',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2340);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repositories = FitnessRepositories.inMemory();
        final pastStart = DateTime(2026, 12, 18, 19, 0).toUtc();
        final existing = WorkoutSession(
          id: 'legacy-null-end',
          startedAt: pastStart,
          endedAt: null,
          status: 'completed',
          exerciseOrder: [bench.id],
          sets: [
            ExerciseSet(
              id: 'set-1',
              exerciseId: bench.id,
              setIndex: 0,
              reps: 10,
              weight: 80,
              completed: true,
            ),
          ],
        );
        await repositories.exerciseTemplates.save(bench);
        await repositories.workoutSessions.save(existing);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              fitnessRepositoriesProvider.overrideWithValue(repositories),
              exerciseDatasetProvider.overrideWith((ref) async => [bench]),
            ],
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: ActiveWorkoutPage(
                exercises: [
                  WorkoutRoutineExercise(
                    exerciseSnapshot: bench,
                    defaultSets: 1,
                    defaultReps: 10,
                    defaultWeight: 80,
                  ),
                ],
                existingSession: existing,
                editOnly: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('edit-workout-date-button')),
          findsOneWidget,
        );
        await tester.tap(find.text('保存修改'));
        await tester.pumpAndSettle();

        final saved = (await repositories.workoutSessions.list()).single;
        expect(saved.startedAt, pastStart);
        expect(saved.endedAt, isNotNull);
        expect(
          saved.endedAt!.difference(saved.startedAt),
          const Duration(minutes: 45),
        );
      },
    );
  });

  group('NeonMotion UI primitives', () {
    testWidgets('GlideOptionSelector updates via tap and horizontal drag', (
      tester,
    ) async {
      var selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                child: StatefulBuilder(
                  builder: (context, setState) => GlideOptionSelector<int>(
                    options: const [
                      GlideOption<int>(value: 0, label: '较快'),
                      GlideOption<int>(value: 1, label: '标准'),
                      GlideOption<int>(value: 2, label: '较慢'),
                    ],
                    selected: selected,
                    onChanged: (value) => setState(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('较慢'));
      await tester.pumpAndSettle();
      expect(selected, 2);

      // Drag from right edge back toward left edge -> selects first option
      final box = tester.getRect(find.byType(GlideOptionSelector<int>));
      await tester.dragFrom(
        Offset(box.right - 20, box.center.dy),
        Offset(-(box.width - 40), 0),
      );
      await tester.pumpAndSettle();
      expect(selected, 0);
    });

    testWidgets(
      'PressableScale with accentGlow, ChromaticBloomText, and showIronBouncyDialog render cleanly',
      (tester) async {
        var tapped = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ChromaticBloomText(
                        'IronLog',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                        showShimmerBars: true,
                      ),
                      const SizedBox(height: 16),
                      PressableScale(
                        accentGlow: true,
                        haptic: true,
                        onTap: () {
                          tapped = true;
                          showIronBouncyDialog<void>(
                            context: context,
                            builder: (dialogCtx) => AlertDialog(
                              title: const Text('弹跳弹窗'),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogCtx).pop(),
                                  child: const Text('关闭'),
                                ),
                              ],
                            ),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(14),
                          child: Text('触发交互'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('IronLog'), findsOneWidget);
        await tester.tap(find.text('触发交互'));
        await tester.pumpAndSettle();
        expect(tapped, isTrue);
        expect(find.text('弹跳弹窗'), findsOneWidget);

        await tester.tap(find.text('关闭'));
        await tester.pumpAndSettle();
        expect(find.text('弹跳弹窗'), findsNothing);
      },
    );
  });
}
