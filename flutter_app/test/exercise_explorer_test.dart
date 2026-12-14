// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_liquid_glasses/flutter_liquid_glasses.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/providers/settings_providers.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/core/ui/glass/glass_card.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/exercises/presentation/exercise_detail_sheet.dart';
import 'package:ironlog/features/exercises/presentation/exercise_explorer_page.dart';
import 'package:ironlog/features/exercises/presentation/exercise_media_stage.dart';
import 'package:ironlog/features/heatmap/presentation/widgets/muscle_heatmap.dart';

void main() {
  final now = DateTime(2026, 12, 12);

  final cableChestFly = ExerciseTemplate(
    id: 'ex-cable-fly',
    name: 'cable standing fly',
    bodyPart: 'chest',
    equipment: 'cable',
    targetMuscleIds: const ['pectorals', 'deltoids'],
    instructionSteps: const ['挺胸收腹，双手握住绳索手柄向前夹胸。'],
    createdAt: now,
    updatedAt: now,
  );

  final smithInclinePress = ExerciseTemplate(
    id: 'ex-smith-incline',
    name: 'smith incline bench press',
    bodyPart: 'chest',
    equipment: 'smith machine',
    targetMuscleIds: const ['pectorals', 'triceps'],
    createdAt: now,
    updatedAt: now,
  );

  final barbellSquat = ExerciseTemplate(
    id: 'ex-barbell-squat',
    name: 'barbell full squat',
    bodyPart: 'upper legs',
    equipment: 'barbell',
    targetMuscleIds: const ['quadriceps', 'glutes'],
    createdAt: now,
    updatedAt: now,
  );

  final leverageRow = ExerciseTemplate(
    id: 'ex-leverage-row',
    name: 'leverage seated row',
    bodyPart: 'back',
    equipment: 'leverage machine',
    targetMuscleIds: const ['lats'],
    createdAt: now,
    updatedAt: now,
  );

  testWidgets(
    'ExerciseExplorerPage filters by equipment chips and initialMuscleFilter',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      final dataset = [
        cableChestFly,
        smithInclinePress,
        barbellSquat,
        leverageRow,
      ];

      Widget buildSubject({String? initialMuscleFilter}) => ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
          exerciseDatasetProvider.overrideWith((ref) async => dataset),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: ExerciseExplorerPage(initialMuscleFilter: initialMuscleFilter),
        ),
      );

      await tester.pumpWidget(buildSubject(initialMuscleFilter: 'pectorals'));
      await tester.pumpAndSettle();

      // Initial muscle filter ('pectorals') shows only chest exercises.
      expect(find.text('cable standing fly'), findsOneWidget);
      expect(find.text('smith incline bench press'), findsOneWidget);
      expect(find.text('杠铃深蹲'), findsNothing);
      expect(find.text('leverage seated row'), findsNothing);

      // Uses GlassCard & ExerciseMediaStage, NEVER GlassSurface in scrolling list.
      expect(find.byType(GlassCard), findsWidgets);
      expect(find.byType(ExerciseMediaStage), findsWidgets);
      expect(find.byType(GlassSurface), findsNothing);

      // Filter by Smith Machine chip.
      await tester.tap(find.text('史密斯机'));
      await tester.pumpAndSettle();
      expect(find.text('smith incline bench press'), findsOneWidget);
      expect(find.text('cable standing fly'), findsNothing);

      // Filter by Cable chip.
      await tester.tap(find.text('龙门架/绳索'));
      await tester.pumpAndSettle();
      expect(find.text('cable standing fly'), findsOneWidget);
      expect(find.text('smith incline bench press'), findsNothing);

      // Reset equipment chip to all equipment.
      await tester.tap(find.text('全部器械'));
      await tester.pumpAndSettle();
      expect(find.text('cable standing fly'), findsOneWidget);
      expect(find.text('smith incline bench press'), findsOneWidget);

      // didUpdateWidget updates _muscleFilter when initialMuscleFilter changes.
      await tester.pumpWidget(buildSubject(initialMuscleFilter: 'quadriceps'));
      await tester.pumpAndSettle();
      expect(find.text('杠铃深蹲'), findsOneWidget);
      expect(find.text('cable standing fly'), findsNothing);

      // Toggle interactive muscle-map filter.
      await tester.tap(find.text('按肌肉图筛选'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(MuscleHeatmap), findsOneWidget);
    },
  );

  testWidgets(
    'ExerciseDetailSheet displays white studio GIF stage, attribution, and toggles pin',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      final exerciseWithMedia = ExerciseTemplate(
        id: 'ex-bench-media',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals', 'triceps'],
        mediaGifPath: 'assets/exercises/videos/nonexistent.gif',
        mediaImagePath: 'assets/exercises/images/nonexistent.png',
        instructionSteps: const ['双脚踩实地面，肩胛骨收紧。', '下放杠铃至下胸线后推起。'],
        createdAt: now,
        updatedAt: now,
      );

      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'session-1',
          startedAt: now.subtract(const Duration(days: 1)),
          endedAt: now
              .subtract(const Duration(days: 1))
              .add(const Duration(minutes: 40)),
          status: 'completed',
          exerciseOrder: [exerciseWithMedia.id],
          sets: [
            ExerciseSet(
              id: 'set-1',
              exerciseId: exerciseWithMedia.id,
              setIndex: 0,
              weight: 80,
              reps: 10,
              completed: true,
              setType: SetType.working,
            ),
          ],
        ),
      );

      var addCalled = false;
      late ProviderContainer container;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showExerciseDetailSheet(
                          context: context,
                          exercise: exerciseWithMedia,
                          onAddToWorkout: () => addCalled = true,
                        );
                      },
                      child: const Text('打开动作详情'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('打开动作详情'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Verify ExerciseMediaStage white studio mat (0xFFFFFFFF, radius 20).
      final stageFinder = find.byType(ExerciseMediaStage);
      expect(stageFinder, findsOneWidget);
      final whiteMatContainer = find.descendant(
        of: stageFinder,
        matching: find.byWidgetPredicate((widget) {
          if (widget is Container && widget.decoration is BoxDecoration) {
            final deco = widget.decoration! as BoxDecoration;
            return deco.color == const Color(0xFFFFFFFF) &&
                deco.borderRadius == BorderRadius.circular(20);
          }
          if (widget is DecoratedBox && widget.decoration is BoxDecoration) {
            final deco = widget.decoration as BoxDecoration;
            return deco.color == const Color(0xFFFFFFFF) &&
                deco.borderRadius == BorderRadius.circular(20);
          }
          return false;
        }),
      );
      expect(whiteMatContainer, findsWidgets);

      // Verify GymVisual attribution, 1RM mini-card, and instruction steps.
      expect(
        find.text('© Gym visual - https://gymvisual.com/'),
        findsOneWidget,
      );
      expect(find.text('综合推算 1RM'), findsOneWidget);
      expect(find.text('双脚踩实地面，肩胛骨收紧。'), findsOneWidget);
      expect(find.text('杠铃卧推'), findsOneWidget);

      // Verify tap-to-pause / replay badge on animated ExerciseMediaStage.
      expect(find.text('暂停'), findsOneWidget);
      await tester.tap(stageFinder);
      await tester.pump();
      expect(find.text('重播'), findsOneWidget);
      await tester.tap(stageFinder);
      await tester.pump();
      expect(find.text('暂停'), findsOneWidget);

      // Toggle pin and verify AppSettings.pinnedExerciseIds updated.
      final pinButton = find.byKey(const Key('exercise-detail-pin-button'));
      expect(pinButton, findsOneWidget);
      await tester.ensureVisible(pinButton);
      await tester.pump();
      await tester.tap(pinButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final pinnedAfterAdd = container
          .read(appSettingsProvider)
          .requireValue
          .pinnedExerciseIds;
      expect(pinnedAfterAdd, contains(exerciseWithMedia.id));

      // Toggle again to unpin.
      await tester.tap(pinButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final pinnedAfterRemove = container
          .read(appSettingsProvider)
          .requireValue
          .pinnedExerciseIds;
      expect(pinnedAfterRemove, isNot(contains(exerciseWithMedia.id)));

      // Verify "加入本次训练" callback works.
      final addBtn = find.text('加入本次训练');
      expect(addBtn, findsOneWidget);
      await tester.ensureVisible(addBtn);
      await tester.pump();
      await tester.tap(addBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(addCalled, isTrue);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ExerciseExplorerPage creates custom exercises and saves to exerciseTemplatesProvider',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ExerciseExplorerPage(showAppBar: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('新建自定义动作'));
      await tester.pumpAndSettle();

      expect(find.text('新建自定义动作'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, '动作名称'), '上斜哑铃飞鸟');
      await tester.tap(find.text('保存动作'));
      await tester.pumpAndSettle();

      expect(find.text('上斜哑铃飞鸟'), findsOneWidget);
      final stored = await repositories.exerciseTemplates.list();
      expect(stored.map((e) => e.name), contains('上斜哑铃飞鸟'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ExerciseExplorerPage puts pinned and frequently used exercises first and finds 绳索直臂下压',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      final exUnused = ExerciseTemplate(
        id: 'ex-unused',
        name: 'aaa unused press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      final exFrequent = ExerciseTemplate(
        id: 'exercise-dataset:0238',
        name: 'cable straight arm pulldown',
        bodyPart: 'back',
        equipment: 'cable',
        targetMuscleIds: const ['lats'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'freq-s1',
          startedAt: DateTime.utc(2026, 12, 10, 9),
          endedAt: DateTime.utc(2026, 12, 10, 10),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'freq-set-1',
              exerciseId: 'exercise-dataset:0238',
              setIndex: 0,
              reps: 12,
              weight: 33,
              completed: true,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith(
              (ref) async => [exUnused, exFrequent],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const ExerciseExplorerPage(showAppBar: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pulldownPos = tester.getTopLeft(find.text('绳索直臂下压'));
      final unusedPos = tester.getTopLeft(find.text('aaa unused press'));
      expect(pulldownPos.dy, lessThan(unusedPos.dy));
      expect(tester.takeException(), isNull);
    },
  );
}
