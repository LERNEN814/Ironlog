// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_liquid_glasses/flutter_liquid_glasses.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/app.dart';
import 'package:ironlog/core/audio/rest_audio_service.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_routine_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/settings/app_settings.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/core/ui/glass/iron_glass_surface.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/heatmap/presentation/widgets/muscle_heatmap.dart';
import 'package:ironlog/features/shell/app_shell_page.dart';
import 'package:ironlog/features/workout/application/rest_timer_controller.dart';
import 'package:ironlog/features/workout/presentation/active_workout_page.dart';
import 'package:ironlog/features/workout/presentation/widgets/exercise_swap_sheet.dart';
import 'package:ironlog/features/workout/presentation/widgets/post_workout_checkin_sheet.dart';
import 'package:ironlog/features/workout/presentation/widgets/rest_timer_capsule.dart';
import 'package:ironlog/features/workout/presentation/widgets/set_row_card.dart';
import 'package:ironlog/features/workout/presentation/workout_setup_page.dart';
import 'package:ironlog/features/workout/presentation/workout_tab_page.dart';

class _NoopRestAudioBridge implements RestAudioBridge {
  const _NoopRestAudioBridge();

  @override
  Future<bool> cancelRestTimer() async => true;

  @override
  Future<bool> isHeadsetConnected() async => false;

  @override
  Future<bool> playPreviewCue({
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => true;

  @override
  Future<bool> startRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => true;

  @override
  Future<bool> updateRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => true;
}

ExerciseTemplate _exercise({
  required String id,
  required String name,
  String? equipment = 'barbell',
  String? bodyPart = 'chest',
  List<String> muscles = const ['pectorals'],
  int defaultSets = 2,
  int defaultReps = 10,
}) {
  final ts = DateTime(2026, 12, 1);
  return ExerciseTemplate(
    id: id,
    name: name,
    equipment: equipment,
    bodyPart: bodyPart,
    targetMuscleIds: muscles,
    defaultSets: defaultSets,
    defaultReps: defaultReps,
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  testWidgets(
    'WorkoutSetupPage puts pinned and high-usage exercises at the top',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      await repositories.settings.write(
        const AppSettings(
          weightUnit: WeightUnit.lb,
          pinnedExerciseIds: ['ex-pinned'],
        ),
      );

      final exUnused = _exercise(
        id: 'ex-unused',
        name: '未使用侧平举',
        equipment: 'dumbbell',
        bodyPart: 'shoulders',
        muscles: const ['deltoids'],
      );
      final exRecent = _exercise(
        id: 'ex-recent',
        name: '高频划船一',
        equipment: 'cable',
        bodyPart: 'back',
        muscles: const ['lats'],
      );
      final exFrequent = _exercise(
        id: 'ex-frequent',
        name: '最常卧推二',
        equipment: 'barbell',
        bodyPart: 'chest',
        muscles: const ['pectorals'],
      );
      final exPinned = _exercise(
        id: 'ex-pinned',
        name: '置顶史密斯推胸',
        equipment: 'smith machine',
        bodyPart: 'chest',
        muscles: const ['pectorals'],
      );

      final now = DateTime.utc(2026, 12, 10);
      for (var i = 0; i < 3; i++) {
        await repositories.workoutSessions.save(
          WorkoutSession(
            id: 'freq-$i',
            startedAt: now.subtract(Duration(days: i + 2)),
            endedAt: now.subtract(Duration(days: i + 2)),
            status: 'completed',
            sets: [
              ExerciseSet(
                id: 'fs-$i',
                exerciseId: 'ex-frequent',
                setIndex: 0,
                reps: 10,
                weight: 60,
                completed: true,
              ),
            ],
          ),
        );
      }
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'recent-1',
          startedAt: now.subtract(const Duration(days: 1)),
          endedAt: now.subtract(const Duration(days: 1)),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'rs-1',
              exerciseId: 'ex-recent',
              setIndex: 0,
              reps: 12,
              weight: 40,
              completed: true,
            ),
          ],
        ),
      );

      List<WorkoutRoutineExercise>? result;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () async {
                      result = await Navigator.of(context)
                          .push<List<WorkoutRoutineExercise>>(
                            MaterialPageRoute(
                              builder: (_) => WorkoutSetupPage(
                                availableExercises: [
                                  exUnused,
                                  exRecent,
                                  exFrequent,
                                  exPinned,
                                ],
                              ),
                            ),
                          );
                    },
                    child: const Text('打开选动作'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('打开选动作'));
      await tester.pumpAndSettle();

      expect(find.text('常用与置顶动作'), findsOneWidget);
      expect(find.text('置顶史密斯推胸'), findsOneWidget);
      expect(find.text('最常卧推二'), findsOneWidget);
      expect(find.text('高频划船一'), findsOneWidget);

      // Verify exact ranking order: pinned > usageCount(3) > usageCount(1)
      final pinnedY = tester.getTopLeft(find.text('置顶史密斯推胸')).dy;
      final frequentY = tester.getTopLeft(find.text('最常卧推二')).dy;
      final recentY = tester.getTopLeft(find.text('高频划船一')).dy;
      expect(pinnedY, lessThan(frequentY));
      expect(frequentY, lessThan(recentY));

      // Verify muscle map filter toggle embeds MuscleHeatmap
      await tester.tap(find.text('按肌肉图筛选'));
      await tester.pumpAndSettle();
      expect(find.byType(MuscleHeatmap), findsOneWidget);
      await tester.tap(find.text('按肌肉图筛选'));
      await tester.pumpAndSettle();

      // Verify equipment filter chips filter down cleanly (scroll horizontally if needed)
      final chipScrollable = find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.right &&
                widget.physics is! NeverScrollableScrollPhysics,
          )
          .last;
      await tester.scrollUntilVisible(
        find.text('哑铃'),
        120,
        scrollable: chipScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('哑铃'));
      await tester.pumpAndSettle();
      expect(find.text('未使用侧平举'), findsOneWidget);
      expect(find.text('最常卧推二'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('全部器械'),
        -120,
        scrollable: chipScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('全部器械'));
      await tester.pumpAndSettle();

      // Select pinned exercise, enter 176.4 lb, and verify conversion to kg on start.
      await tester.tap(find.text('置顶史密斯推胸'));
      await tester.pumpAndSettle();

      final weightField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == '起始重量',
      );
      await tester.enterText(weightField, '176.4');
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('开始训练（1 个动作）'));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!, hasLength(1));
      expect(result!.single.exerciseSnapshot.id, 'ex-pinned');
      expect(result!.single.defaultWeight, closeTo(80.0, 0.1));
      expect(find.byType(GlassSurface), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ActiveWorkoutPage converts lb entry to kg on save and triggers rest timer on checkmark',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      await repositories.settings.write(
        const AppSettings(weightUnit: WeightUnit.lb, defaultRestSeconds: 90),
      );
      final bench = _exercise(
        id: 'bench-lb-test',
        name: 'barbell bench press',
        defaultSets: 1,
        defaultReps: 8,
      );
      // Seed prior session with 70 kg so 80 kg triggers a live PR badge.
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'prior-bench',
          startedAt: DateTime.utc(2026, 12, 1),
          endedAt: DateTime.utc(2026, 12, 1, 1),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'prior-s1',
              exerciseId: 'bench-lb-test',
              setIndex: 0,
              reps: 8,
              weight: 70.0,
              completed: true,
            ),
          ],
        ),
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return ActiveWorkoutPage(
                  exercises: [
                    WorkoutRoutineExercise(
                      exerciseSnapshot: bench,
                      defaultSets: 1,
                      defaultReps: 8,
                      defaultWeight: 0,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SetRowCard), findsOneWidget);
      expect(find.text('上次：154.3 lb × 8'), findsOneWidget);

      final weightField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            (widget.decoration?.labelText?.contains('lb') ?? false),
      );
      expect(weightField, findsOneWidget);
      await tester.enterText(weightField, '176.4');
      await tester.pump();

      final checkFinder = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
      );
      expect(checkFinder, findsOneWidget);
      await tester.tap(checkFinder);
      await tester.pump();

      final sessions = await repositories.workoutSessions.list();
      final active = sessions.firstWhere((s) => s.id.startsWith('active-'));
      expect(active.sets.single.completed, isTrue);
      expect(active.sets.single.unit, WeightUnit.lb);
      expect(active.sets.single.weight, closeTo(80.0, 0.1));

      expect(find.text('PR'), findsOneWidget);

      final timerState = container.read(restTimerProvider);
      expect(timerState.isRunning, isTrue);
      expect(timerState.remainingSeconds, 90);

      // Clean up running timer so no pending periodic timer remains at teardown.
      await tester.tap(find.text('跳过'));
      await tester.pumpAndSettle();
      expect(container.read(restTimerProvider).isRunning, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('RestTimerCapsule adjusts by -30s and +30s and skips cleanly', (
    tester,
  ) async {
    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          restAudioBridgeProvider.overrideWithValue(
            const _NoopRestAudioBridge(),
          ),
        ],
        child: FitnessRecordApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: RestTimerCapsule(),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('01:30'), findsNothing);

    await container.read(restTimerProvider.notifier).start(90);
    await tester.pump();

    expect(find.text('组间休息'), findsOneWidget);
    expect(find.text('01:30'), findsOneWidget);
    expect(find.text('-30s'), findsOneWidget);
    expect(find.text('+30s'), findsOneWidget);
    expect(find.text('跳过'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is IronGlassSurface && w.tier == IronGlassTier.floating,
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('+30s'));
    await tester.pump();
    expect(find.text('02:00'), findsOneWidget);
    expect(container.read(restTimerProvider).remainingSeconds, 120);

    await tester.tap(find.text('-30s'));
    await tester.pump();
    expect(find.text('01:30'), findsOneWidget);
    expect(container.read(restTimerProvider).remainingSeconds, 90);

    // Expand presets and select 60s
    await tester.tap(find.text('01:30'));
    await tester.pumpAndSettle();
    expect(find.text('60s'), findsOneWidget);
    expect(find.text('120s'), findsOneWidget);
    expect(find.text('180s'), findsOneWidget);

    await tester.tap(find.text('60s'));
    await tester.pump();
    expect(find.text('01:00'), findsOneWidget);

    // Subtract 30s twice -> finishes cleanly without negative seconds.
    await tester.tap(find.text('-30s'));
    await tester.pump();
    expect(find.text('00:30'), findsOneWidget);

    await tester.tap(find.text('-30s'));
    await tester.pumpAndSettle();
    final finishedState = container.read(restTimerProvider);
    expect(finishedState.isRunning, isFalse);
    expect(finishedState.remainingSeconds, 0);

    // Start again and verify skip resets cleanly.
    await container.read(restTimerProvider.notifier).start(90);
    await tester.pump();
    expect(find.text('01:30'), findsOneWidget);
    await tester.tap(find.text('跳过'));
    await tester.pumpAndSettle();
    expect(container.read(restTimerProvider), const RestTimerState.idle());
    expect(find.text('组间休息'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ExerciseSwapSheet preserves completed sets when swapping mid-exercise and replaces cleanly when 0 completed sets',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final exA = _exercise(
        id: 'swap-a',
        name: '杠铃平板卧推',
        muscles: const ['pectorals'],
        defaultSets: 4,
        defaultReps: 10,
      );
      final exB = _exercise(
        id: 'swap-b',
        name: '上斜哑铃卧推',
        equipment: 'dumbbell',
        muscles: const ['pectorals'],
        defaultSets: 3,
        defaultReps: 12,
      );
      final exC = _exercise(
        id: 'swap-c',
        name: '史密斯器械推胸',
        equipment: 'smith machine',
        muscles: const ['pectorals'],
        defaultSets: 3,
        defaultReps: 10,
      );
      final exLeg = _exercise(
        id: 'swap-leg',
        name: '杠铃深蹲',
        bodyPart: 'upper legs',
        muscles: const ['quadriceps'],
        defaultSets: 3,
        defaultReps: 8,
      );

      await repositories.exerciseTemplates.save(exA);
      await repositories.exerciseTemplates.save(exB);
      await repositories.exerciseTemplates.save(exC);
      await repositories.exerciseTemplates.save(exLeg);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: ActiveWorkoutPage(
              exercises: [
                WorkoutRoutineExercise(
                  exerciseSnapshot: exA,
                  defaultSets: 4,
                  defaultReps: 10,
                  defaultWeight: 60,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Complete 2 of 4 sets for Exercise A.
      final checks = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
      );
      expect(checks, findsNWidgets(4));
      await tester.tap(checks.at(0));
      await tester.pump();
      await tester.tap(checks.at(1));
      await tester.pump();

      // Dismiss timer so settle/scroll stays fast.
      if (find.text('跳过').evaluate().isNotEmpty) {
        await tester.tap(find.text('跳过'));
        await tester.pumpAndSettle();
      }

      // Case 1: Swap A (2 completed + 2 incomplete) -> B
      await tester.tap(find.text('替换动作'));
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseSwapSheet), findsOneWidget);
      // Same-muscle default filter shows exB/exC, hides exLeg
      expect(find.text('上斜哑铃卧推'), findsOneWidget);
      expect(find.text('杠铃深蹲'), findsNothing);

      // Verify toggling filter reveals non-chest exercises, then toggle back
      await tester.tap(find.text('全部动作'));
      await tester.pumpAndSettle();
      expect(find.text('杠铃深蹲'), findsOneWidget);
      await tester.tap(find.textContaining('仅同目标肌群'));
      await tester.pumpAndSettle();
      expect(find.text('杠铃深蹲'), findsNothing);

      await tester.tap(find.text('上斜哑铃卧推'));
      await tester.pumpAndSettle();

      var sessions = await repositories.workoutSessions.list();
      var session = sessions.single;
      expect(session.exerciseOrder, ['swap-a', 'swap-b']);
      final aSets = session.sets
          .where((s) => s.exerciseId == 'swap-a')
          .toList();
      final bSets = session.sets
          .where((s) => s.exerciseId == 'swap-b')
          .toList();
      expect(aSets, hasLength(2));
      expect(aSets.every((s) => s.completed), isTrue);
      expect(bSets, hasLength(2));
      expect(bSets.every((s) => !s.completed), isTrue);

      // Case 2: Swap B (0 completed sets) -> C; already-active A & B must be excluded from swap sheet
      await tester.tap(find.text('替换动作'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ExerciseSwapSheet),
          matching: find.text('杠铃平板卧推'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(ExerciseSwapSheet),
          matching: find.text('上斜哑铃卧推'),
        ),
        findsNothing,
      );
      await tester.tap(find.text('史密斯器械推胸'));
      await tester.pumpAndSettle();

      sessions = await repositories.workoutSessions.list();
      session = sessions.single;
      expect(session.exerciseOrder, ['swap-a', 'swap-c']);
      expect(session.sets.where((s) => s.exerciseId == 'swap-b'), isEmpty);
      expect(
        session.sets.where((s) => s.exerciseId == 'swap-a' && s.completed),
        hasLength(2),
      );
      final cSets = session.sets
          .where((s) => s.exerciseId == 'swap-c')
          .toList();
      expect(cSets, isNotEmpty);
      expect(cSets.every((s) => !s.completed), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Finishing workout opens PostWorkoutCheckinSheet and persists sleepQuality and energyLevel',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final bench = _exercise(
        id: 'checkin-bench',
        name: '杠铃卧推',
        defaultSets: 1,
        defaultReps: 10,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ActiveWorkoutPage(
                          exercises: [
                            WorkoutRoutineExercise(
                              exerciseSnapshot: bench,
                              defaultSets: 1,
                              defaultReps: 10,
                              defaultWeight: 80,
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: const Text('开始测试训练'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Flow A: Rate sleep=4, energy=5, save as routine -> persists ratings & routine & shows summary
      await tester.tap(find.text('开始测试训练'));
      await tester.pumpAndSettle();

      final check = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
      );
      await tester.tap(check);
      await tester.pump();
      await tester.tap(find.text('完成训练'));
      await tester.pumpAndSettle();

      expect(find.byType(PostWorkoutCheckinSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sleep-rating-4')));
      await tester.tap(find.byKey(const ValueKey('energy-rating-5')));
      await tester.pump();

      await tester.tap(find.text('保存为分化计划'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('checkin-routine-name')),
        '胸肩分化',
      );
      await tester.tap(find.text('完成并保存'));
      await tester.pumpAndSettle();

      final sessions = await repositories.workoutSessions.list();
      expect(sessions, hasLength(1));
      final saved = sessions.single;
      expect(saved.status, 'completed');
      expect(saved.endedAt, isNotNull);
      expect(saved.sleepQuality, 4);
      expect(saved.energyLevel, 5);
      expect(saved.schemaVersion, 2);

      final routines = await repositories.workoutRoutineTemplates.list();
      expect(routines, hasLength(1));
      expect(routines.single.name, '胸肩分化');

      expect(find.textContaining('800'), findsWidgets);
      expect(find.text('绝对重量 PR'), findsOneWidget);
      expect(find.textContaining('新推算 1RM PR'), findsOneWidget);
      await tester.tap(find.text('回到训练页'));
      await tester.pumpAndSettle();
      expect(find.byType(ActiveWorkoutPage), findsNothing);

      // Flow B: 跳过评分直接保存 leaves sleepQuality == null && energyLevel == null
      await tester.tap(find.text('开始测试训练'));
      await tester.pumpAndSettle();
      final check2 = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
      );
      await tester.tap(check2);
      await tester.pump();
      await tester.tap(find.text('完成训练'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('跳过评分直接保存'));
      await tester.pumpAndSettle();

      final allSessions = await repositories.workoutSessions.list();
      expect(allSessions, hasLength(2));
      final skipped = allSessions.firstWhere((s) => s.id != saved.id);
      expect(skipped.status, 'completed');
      expect(skipped.sleepQuality, isNull);
      expect(skipped.energyLevel, isNull);
      expect(skipped.schemaVersion, 2);
      await tester.tap(find.text('回到训练页'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppShellPage wires WorkoutTabPage, RestTimerCapsule, and HomePage callbacks',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final bench = _exercise(id: 'tab-bench', name: '杠铃卧推');
      await repositories.exerciseTemplates.save(bench);
      await repositories.workoutRoutineTemplates.save(
        WorkoutRoutineTemplate(
          id: 'tab-push',
          name: '推日分化',
          exercises: [
            WorkoutRoutineExercise(
              exerciseSnapshot: bench,
              defaultSets: 2,
              defaultReps: 10,
              defaultWeight: 60,
            ),
          ],
          createdAt: DateTime(2026, 12, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Tapping routine chip on HomePage opens ActiveWorkoutPage directly.
      await tester.scrollUntilVisible(
        find.text('推日分化'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('推日分化'));
      await tester.pumpAndSettle();
      expect(find.byType(ActiveWorkoutPage), findsOneWidget);
      await tester.tap(find.text('暂停'));
      await tester.pumpAndSettle();

      // Switch to 训练 tab -> WorkoutTabPage shows paused session + split plan + 自由开始训练.
      await tester.tap(find.text('训练'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkoutTabPage), findsOneWidget);
      expect(find.text('自由开始训练'), findsWidgets);
      expect(find.text('基础分化计划'), findsWidgets);
      expect(find.text('推日分化'), findsWidgets);
      expect(find.text('未完成的训练'), findsOneWidget);

      // Rename split routine via popup menu
      await tester.tap(find.byTooltip('更多操作').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('重命名'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '胸肩推日');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('胸肩推日'), findsWidgets);

      // Discard paused session with confirmation
      await tester.tap(find.text('丢弃'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '丢弃'));
      await tester.pumpAndSettle();
      expect(find.text('暂停中的训练'), findsNothing);
      expect(await repositories.workoutSessions.list(), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ActiveWorkoutPage warmup triggers 90s rest timer, uncheck skips, and per-exercise rest persists',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final squat = _exercise(
        id: 'squat-rest-test',
        name: '杠铃深蹲',
        bodyPart: 'upper legs',
        muscles: const ['quadriceps'],
        defaultSets: 1,
        defaultReps: 5,
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [squat]),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return ActiveWorkoutPage(
                  exercises: [
                    WorkoutRoutineExercise(
                      exerciseSnapshot: squat,
                      defaultSets: 1,
                      defaultReps: 5,
                      defaultWeight: 100,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Update per-exercise rest duration to 150s
      await tester.tap(find.text('休息 90s'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('150s'));
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('休息 150s'), findsOneWidget);
      final savedSettings = await repositories.settings.read();
      expect(savedSettings.exerciseRestSeconds['squat-rest-test'], 150);

      // Cycle SetType N -> W (warmup) and check off -> starts default 90s warmup rest timer
      // even though working-set rest was customized to 150s.
      await tester.tap(find.text('N'));
      await tester.pump();
      expect(find.text('W'), findsOneWidget);

      final check = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
      );
      await tester.tap(check);
      await tester.pump();
      expect(container.read(restTimerProvider).isRunning, isTrue);
      expect(container.read(restTimerProvider).remainingSeconds, 90);

      // Skip warmup timer, uncheck -> does not restart rest timer.
      await tester.tap(find.text('跳过'));
      await tester.pumpAndSettle();
      expect(container.read(restTimerProvider).isRunning, isFalse);

      await tester.tap(check);
      await tester.pump();
      expect(container.read(restTimerProvider).isRunning, isFalse);

      // Cycle W -> D (drop) and check off -> starts rest timer with 150s
      await tester.tap(find.text('W'));
      await tester.pump();
      expect(find.text('D'), findsOneWidget);

      await tester.tap(check);
      await tester.pump();
      expect(container.read(restTimerProvider).isRunning, isTrue);
      expect(container.read(restTimerProvider).remainingSeconds, 150);

      await tester.tap(find.text('跳过'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ActiveWorkoutPage prefill from history matches set count, weights, reps, volume, and set types',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final bench = _exercise(
        id: 'prefill-bench-5',
        name: '杠铃卧推',
        defaultSets: 3,
        defaultReps: 10,
      );
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'prev-5-sets',
          startedAt: DateTime.utc(2026, 12, 24, 10),
          endedAt: DateTime.utc(2026, 12, 24, 11),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'h0',
              exerciseId: 'prefill-bench-5',
              setIndex: 0,
              reps: 12,
              weight: 40,
              setType: SetType.warmup,
              completed: true,
            ),
            ExerciseSet(
              id: 'h1',
              exerciseId: 'prefill-bench-5',
              setIndex: 1,
              reps: 8,
              weight: 80,
              setType: SetType.working,
              completed: true,
            ),
            ExerciseSet(
              id: 'h2',
              exerciseId: 'prefill-bench-5',
              setIndex: 2,
              reps: 8,
              weight: 80,
              setType: SetType.working,
              completed: true,
            ),
            ExerciseSet(
              id: 'h3',
              exerciseId: 'prefill-bench-5',
              setIndex: 3,
              reps: 6,
              weight: 85,
              setType: SetType.working,
              completed: true,
            ),
            ExerciseSet(
              id: 'h4',
              exerciseId: 'prefill-bench-5',
              setIndex: 4,
              reps: 6,
              weight: 85,
              setType: SetType.drop,
              completed: true,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: ActiveWorkoutPage(
              exercises: [
                WorkoutRoutineExercise(
                  exerciseSnapshot: bench,
                  defaultSets: 3,
                  defaultReps: 10,
                  defaultWeight: 0,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Starts at 3 default sets; banner mentions total count from last session.
      expect(find.byType(SetRowCard), findsNWidgets(3));
      expect(find.textContaining('共 5 组'), findsOneWidget);

      await tester.tap(find.text('沿用上次'));
      await tester.pumpAndSettle();

      expect(find.byType(SetRowCard), findsNWidgets(5));
      final savedSessions = await repositories.workoutSessions.list();
      final active = savedSessions.firstWhere((s) => s.id.startsWith('active-'));
      expect(active.sets, hasLength(5));
      expect(active.sets.map((s) => s.weight).toList(), [40, 80, 80, 85, 85]);
      expect(active.sets.map((s) => s.reps).toList(), [12, 8, 8, 6, 6]);
      expect(active.sets.map((s) => s.setType).toList(), [
        SetType.warmup,
        SetType.working,
        SetType.working,
        SetType.working,
        SetType.drop,
      ]);
      final copiedVolume = active.sets.fold<double>(0, (sum, s) => sum + s.volume);
      expect(copiedVolume, 40 * 12 + 80 * 8 + 80 * 8 + 85 * 6 + 85 * 6);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ActiveWorkoutPage system back pauses session and stops running rest timer',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final bench = _exercise(
        id: 'back-pause-bench',
        name: '杠铃卧推',
        defaultSets: 2,
        defaultReps: 10,
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ActiveWorkoutPage(
                            exercises: [
                              WorkoutRoutineExercise(
                                exerciseSnapshot: bench,
                                defaultSets: 2,
                                defaultReps: 10,
                                defaultWeight: 60,
                              ),
                            ],
                          ),
                        ),
                      ),
                      child: const Text('进入训练'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('进入训练'));
      await tester.pumpAndSettle();
      expect(find.byType(ActiveWorkoutPage), findsOneWidget);

      final firstCheck = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
      );
      await tester.tap(firstCheck.first);
      await tester.pump();
      expect(container.read(restTimerProvider).isRunning, isTrue);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(ActiveWorkoutPage), findsNothing);
      final sessions = await repositories.workoutSessions.list();
      expect(sessions, hasLength(1));
      expect(sessions.single.status, 'paused');
      expect(container.read(restTimerProvider).isRunning, isFalse);
      expect(container.read(restTimerProvider).isActive, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PostWorkoutCheckinSheet unlocks saving and renders inline error when onSubmit throws',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PostWorkoutCheckinSheet(
              priorSessions: const <WorkoutSession>[],
              weightUnit: WeightUnit.kg,
              exerciseNamesById: const <String, String>{},
              onSubmit:
                  ({
                    int? sleepQuality,
                    int? energyLevel,
                    String? notes,
                    String? routineName,
                  }) async {
                    throw StateError('disk full');
                  },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('完成并保存'));
      await tester.pumpAndSettle();

      expect(find.text('保存失败，请重试。'), findsOneWidget);
      final submitButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '完成并保存'),
      );
      expect(submitButton.onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ActiveWorkoutPage propagates weight/reps, supports swipe duplicate/delete, per-side toggle, add-exercise sync, and editOnly mode',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final dbPress = ExerciseTemplate(
        id: 'db-incline',
        name: '哑铃上斜卧推',
        bodyPart: 'chest',
        equipment: 'dumbbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      final barbellBench = ExerciseTemplate(
        id: 'bb-bench',
        name: '杠铃卧推',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      await repositories.exerciseTemplates.save(dbPress);
      await repositories.exerciseTemplates.save(barbellBench);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith(
              (ref) async => [dbPress, barbellBench],
            ),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return ActiveWorkoutPage(
                  exercises: [
                    WorkoutRoutineExercise(
                      exerciseSnapshot: dbPress,
                      defaultSets: 2,
                      defaultReps: 10,
                      defaultWeight: 20,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Set 1 weight edit propagates to uncompleted Set 2
      final set1Card = find.byType(SetRowCard).first;
      final set1WeightField = find.descendant(
        of: set1Card,
        matching: find.byType(TextField).first,
      );
      await tester.enterText(set1WeightField, '25');
      await tester.pumpAndSettle();

      var sessions = await repositories.workoutSessions.list();
      expect(sessions.single.sets, hasLength(2));
      expect(sessions.single.sets[0].weight, closeTo(25.0, 0.01));
      expect(sessions.single.sets[1].weight, closeTo(25.0, 0.01));

      // 2. Per-side toggle chip works for dumbbell exercise and doubles volume
      expect(find.text('合并重量'), findsOneWidget);
      await tester.tap(find.text('合并重量'));
      await tester.pumpAndSettle();
      expect(find.text('单边重量 ×2'), findsOneWidget);
      expect(find.text('单边 kg'), findsNWidgets(2));
      sessions = await repositories.workoutSessions.list();
      expect(sessions.single.sets.every((s) => s.isPerSideWeight), isTrue);
      expect(sessions.single.sets.first.effectiveWeight, closeTo(50.0, 0.01));

      // 3. Right swipe duplicates set -> 3 sets
      await tester.fling(
        find.byType(SetRowCard).first,
        const Offset(600, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.byType(SetRowCard), findsNWidgets(3));

      // 4. Left swipe deletes set -> back to 2 sets
      await tester.fling(
        find.byType(SetRowCard).first,
        const Offset(-600, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.byType(SetRowCard), findsNWidgets(2));

      // 5. Adding exercise after last exercise updates PageView & barbell hides per-side toggle
      await tester.tap(find.byKey(const Key('workout-add-exercise-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('杠铃卧推'));
      await tester.pumpAndSettle();
      expect(find.text('合并重量'), findsNothing);
      expect(find.text('单边重量 ×2'), findsNothing);

      // 6. editOnly mode does not start timer and preserves timestamps
      final editedSession = WorkoutSession(
        id: 'history-edit-session',
        startedAt: DateTime.utc(2026, 12, 10, 9),
        endedAt: DateTime.utc(2026, 12, 10, 10),
        status: 'completed',
        exerciseOrder: ['bb-bench'],
        sets: const [
          ExerciseSet(
            id: 'hes-1',
            exerciseId: 'bb-bench',
            setIndex: 0,
            reps: 8,
            weight: 80,
            completed: true,
          ),
        ],
      );
      await repositories.workoutSessions.save(editedSession);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [barbellBench]),
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: ActiveWorkoutPage(
              exercises: [
                WorkoutRoutineExercise(
                  exerciseSnapshot: barbellBench,
                  defaultSets: 1,
                  defaultReps: 8,
                  defaultWeight: 80,
                ),
              ],
              existingSession: editedSession,
              editOnly: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RestTimerCapsule), findsNothing);
      expect(find.text('保存修改'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('set-check-hes-1')));
      await tester.pump();
      expect(container.read(restTimerProvider).isRunning, isFalse);

      await tester.tap(find.byKey(const ValueKey('set-check-hes-1')));
      await tester.enterText(
        find.descendant(
          of: find.byType(SetRowCard).first,
          matching: find.byType(TextField).first,
        ),
        '90',
      );
      await tester.tap(find.text('保存修改'));
      await tester.pumpAndSettle();

      final savedEdit = await repositories.workoutSessions.getById(
        'history-edit-session',
      );
      expect(savedEdit!.startedAt, editedSession.startedAt);
      expect(savedEdit.endedAt, editedSession.endedAt);
      expect(savedEdit.sets.single.weight, closeTo(90.0, 0.01));
      expect(tester.takeException(), isNull);
    },
  );
}
