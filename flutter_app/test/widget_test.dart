import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ironlog/app.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/models/workout_routine_template.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/features/dashboard/presentation/dashboard_page.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/exercises/presentation/exercise_localization.dart';
import 'package:ironlog/features/heatmap/presentation/widgets/muscle_heatmap.dart';
import 'package:ironlog/features/workout/presentation/active_workout_page.dart';

Future<void> pumpUntilVisible(WidgetTester tester, Finder finder) async {
  for (var tick = 0; tick < 40; tick++) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  testWidgets('dashboard renders the reference heatmap', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('训练概览'), findsOneWidget);
    expect(find.text('肌肉训练热力图'), findsOneWidget);
    expect(find.text('本周训练'), findsOneWidget);
    expect(find.byType(MuscleHeatmap), findsOneWidget);
  });

  testWidgets('dashboard shortcut opens the workout setup tab', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('进入训练'));
    await tester.pumpAndSettle();

    expect(find.text('开始训练'), findsWidgets);
    expect(find.text('直接添加动作'), findsOneWidget);
  });

  testWidgets('exercise explorer filters and expands action details', (
    tester,
  ) async {
    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    for (final exercise in [
      ExerciseTemplate(
        id: 'explorer-chest',
        name: '胸部推举',
        bodyPart: 'chest',
        targetMuscleIds: const ['pectorals'],
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
      ExerciseTemplate(
        id: 'explorer-back',
        name: '背部划船',
        bodyPart: 'back',
        targetMuscleIds: const ['lats'],
        instructionSteps: const ['肩胛下沉，保持躯干稳定。'],
        createdAt: createdAt.add(const Duration(minutes: 1)),
        updatedAt: createdAt.add(const Duration(minutes: 1)),
      ),
      ExerciseTemplate(
        id: 'explorer-back-two',
        name: '划船动作',
        bodyPart: 'back',
        targetMuscleIds: const ['lats'],
        createdAt: createdAt.add(const Duration(minutes: 2)),
        updatedAt: createdAt.add(const Duration(minutes: 2)),
      ),
    ]) {
      await repositories.exerciseTemplates.save(exercise);
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
          exerciseDatasetProvider.overrideWith((ref) async => const []),
        ],
        child: const FitnessRecordApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('动作探索'));
    await tester.pumpAndSettle();

    expect(find.text('搜索动作名称或部位'), findsOneWidget);
    expect(find.text('胸部推举'), findsOneWidget);
    expect(find.text('背部划船'), findsOneWidget);

    final partFilter = find.byType(DropdownButtonFormField<String?>);
    await tester.tap(partFilter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('背部').last);
    await tester.pumpAndSettle();
    expect(find.text('胸部推举'), findsNothing);
    expect(find.text('背部划船'), findsOneWidget);

    await tester.tap(find.text('背部划船'));
    await tester.pumpAndSettle();
    expect(find.text('动作说明'), findsOneWidget);
    expect(find.text('肩胛下沉，保持躯干稳定。'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    expect(find.text('动作说明'), findsNothing);

    await tester.enterText(find.byType(TextField), '背部');
    await tester.pumpAndSettle();
    expect(find.text('划船动作'), findsOneWidget);
    expect(find.text('胸部推举'), findsNothing);

    await tester.tap(partFilter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部部位').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '胸部推举');
    await tester.pumpAndSettle();
    expect(find.text('胸部推举'), findsNWidgets(2));
    expect(find.text('背部划船'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('动作探索'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history calendar marks body parts and retains statistics', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repositories = FitnessRepositories.inMemory();
    final now = DateTime.now();
    await repositories.exerciseTemplates.save(
      ExerciseTemplate(
        id: 'calendar-bench',
        name: '卧推',
        bodyPart: 'chest',
        targetMuscleIds: const ['pectorals'],
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repositories.workoutSessions.save(
      WorkoutSession(
        id: 'calendar-session',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 40)),
        status: 'completed',
        sets: const [
          ExerciseSet(
            id: 'calendar-set',
            exerciseId: 'calendar-bench',
            setIndex: 0,
            reps: 8,
            weight: 60,
            completed: true,
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
          exerciseDatasetProvider.overrideWith((ref) async => const []),
        ],
        child: const FitnessRecordApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('历史').last);
    await tester.pumpAndSettle();

    expect(find.text('日历'), findsOneWidget);
    expect(find.text('统计'), findsOneWidget);
    expect(find.text('胸部'), findsWidgets);
    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(find.text('体重趋势'), findsOneWidget);
    expect(find.text('累计训练量'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard exposes an accessible default heatmap date range', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final rangeButton = find.widgetWithText(OutlinedButton, '最近 28 天');
      expect(rangeButton, findsOneWidget);
      final semanticsNode = tester.getSemantics(rangeButton);
      expect(semanticsNode.flagsCollection.isButton, isTrue);
      expect(semanticsNode.label, '最近 28 天');
      expect(find.text('最近 28 天'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'selected date range with no completed sessions renders the heatmap empty state',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      final createdAt = DateTime(2026, 1, 1);
      await repositories.exerciseTemplates.save(
        ExerciseTemplate(
          id: 'bench',
          name: '卧推',
          targetMuscleIds: const ['pectorals'],
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'january-session',
          startedAt: DateTime(2026, 1, 15, 9),
          endedAt: DateTime(2026, 1, 15, 10),
          templateId: 'bench',
          sets: const [
            ExerciseSet(
              id: 'january-set',
              exerciseId: 'bench',
              setIndex: 0,
              reps: 8,
              weight: 60,
              completed: true,
            ),
          ],
        ),
      );

      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              fitnessRepositoriesProvider.overrideWithValue(repositories),
              heatmapDateRangeProvider.overrideWith(
                (ref) => DateTimeRange(
                  start: DateTime(2026, 2, 1),
                  end: DateTime(2026, 2, 2),
                ),
              ),
            ],
            child: const FitnessRecordApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('肌肉训练热力图'), findsOneWidget);
        final noDataText = find.text('所选日期范围内没有已完成训练，调整日期后重试。');
        expect(noDataText, findsOneWidget);
        expect(
          tester.getSemantics(noDataText).label,
          contains('所选日期范围内没有已完成训练，热力图显示为空'),
        );
        final rangeButton = find.widgetWithText(OutlinedButton, '02/01-02/02');
        expect(rangeButton, findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'heatmap date range picker can be cancelled without changing default',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(OutlinedButton, '最近 28 天'));
        await tester.pumpAndSettle();
        expect(find.byType(DateRangePickerDialog), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.widgetWithText(OutlinedButton, '最近 28 天'), findsOneWidget);
        expect(
          tester
              .getSemantics(find.widgetWithText(OutlinedButton, '最近 28 天'))
              .label,
          '最近 28 天',
        );
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('workout history exposes an accessible date filter', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();
      await tester.tap(find.text('训练'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('筛选训练记录'));
      await tester.pumpAndSettle();
      final dateFilter = find.bySemanticsLabel('训练历史日期筛选，未选择日期');
      expect(dateFilter, findsOneWidget);
      expect(find.text('日期'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'workout history date filter can be cancelled without changing state',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();
        await tester.tap(find.text('训练'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('筛选训练记录'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('日期'));
        await tester.pumpAndSettle();
        expect(find.byType(DateRangePickerDialog), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('日期'), findsOneWidget);
        expect(find.bySemanticsLabel('训练历史日期筛选，未选择日期'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'swiping a workout history card removes it without a dismissed-widget error',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'dismiss-session',
          startedAt: DateTime(2026, 10, 4, 12),
          endedAt: DateTime(2026, 10, 4, 13),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'dismiss-set',
              exerciseId: 'dismiss-exercise',
              setIndex: 0,
              reps: 8,
              weight: 20,
            ),
          ],
        ),
      );

      await tester.pumpWidget(buildApp(repositories: repositories));
      await tester.pumpAndSettle();
      await tester.tap(find.text('训练'));
      await tester.pumpAndSettle();

      final card = find.byType(Dismissible);
      expect(card, findsOneWidget);
      await tester.drag(card, const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(Dismissible), findsNothing);
      expect(await repositories.workoutSessions.list(), isEmpty);
    },
  );

  testWidgets('training setup owns the action library and all-actions entry', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          exerciseDatasetProvider.overrideWith((ref) async => const []),
        ],
        child: const FitnessRecordApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();

    expect(find.text('开始训练'), findsWidgets);
    expect(find.text('直接添加动作'), findsOneWidget);
    expect(find.text('动作库'), findsNothing);

    await tester.tap(find.text('直接添加动作'));
    await tester.pumpAndSettle();
    await pumpUntilVisible(tester, find.text('本次训练'));
    expect(find.text('本次训练'), findsOneWidget);
    expect(find.text('动作库'), findsOneWidget);
    await tester.tap(find.text('动作库'));
    await tester.pumpAndSettle();
    expect(find.text('动作库暂为空，请从“全部动作”中添加。'), findsOneWidget);
    expect(find.text('全部动作'), findsOneWidget);
  });

  testWidgets('workout muscle filter deduplicates repeated target muscles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    for (final exercise in [
      ExerciseTemplate(
        id: 'back-one',
        name: '背部动作一',
        targetMuscleIds: const ['back'],
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
      ExerciseTemplate(
        id: 'back-two',
        name: '背部动作二',
        targetMuscleIds: const ['back'],
        createdAt: createdAt.add(const Duration(minutes: 1)),
        updatedAt: createdAt.add(const Duration(minutes: 1)),
      ),
    ]) {
      await repositories.exerciseTemplates.save(exercise);
    }

    await tester.pumpWidget(buildApp(repositories: repositories));
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('筛选训练记录'));
    await tester.pumpAndSettle();

    final muscleFilter = find.byWidgetPredicate(
      (widget) =>
          (widget is DropdownButton<String> &&
              widget.items?.any((item) => item.value == 'back') == true) ||
          (widget is DropdownButton<String?> &&
              widget.items?.any((item) => item.value == 'back') == true),
    );
    expect(muscleFilter, findsOneWidget);
    await tester.tap(muscleFilter);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('背部'), findsOneWidget);
  });

  testWidgets('legacy category values remain usable in the action library', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    await repositories.exerciseTemplates.save(
      ExerciseTemplate(
        id: 'legacy-back',
        name: '旧背部动作',
        category: 'back',
        targetMuscleIds: const ['lats'],
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
          exerciseDatasetProvider.overrideWith((ref) async => const []),
        ],
        child: const FitnessRecordApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('直接添加动作'));
    await tester.pumpAndSettle();
    await pumpUntilVisible(tester, find.text('本次训练'));

    expect(tester.takeException(), isNull);
    expect(find.text('动作库'), findsOneWidget);
    await tester.tap(find.text('动作库'));
    await tester.pumpAndSettle();
    expect(find.text('旧背部动作'), findsOneWidget);
    await tester.tap(find.byTooltip('添加动作'));
    await tester.pumpAndSettle();
    expect(find.text('本次训练'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty target muscle ids do not duplicate the all-muscles item', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    await repositories.exerciseTemplates.save(
      ExerciseTemplate(
        id: 'blank-muscle',
        name: '空肌群动作',
        targetMuscleIds: const ['', 'back', 'back'],
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    await tester.pumpWidget(buildApp(repositories: repositories));
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('筛选训练记录'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('全部肌群'), findsOneWidget);
  });

  testWidgets(
    'workout history filters fit a 360 dp viewport with long exercise names',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final createdAt = DateTime(2026, 10, 1);
      const exerciseNames = [
        '3/4 sit-up',
        'alternate lateral pulldown',
        'assisted standing triceps extension (with towel)',
        'balance board',
      ];
      for (var index = 0; index < exerciseNames.length; index++) {
        await repositories.exerciseTemplates.save(
          ExerciseTemplate(
            id: 'overflow-filter-$index',
            name: exerciseNames[index],
            targetMuscleIds: const ['back'],
            createdAt: createdAt.add(Duration(minutes: index)),
            updatedAt: createdAt.add(Duration(minutes: index)),
          ),
        );
      }

      await tester.pumpWidget(buildApp(repositories: repositories));
      await tester.pumpAndSettle();
      await tester.tap(find.text('训练'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('筛选训练记录'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -1400),
      );
      await tester.pumpAndSettle();

      expect(find.text('全部动作'), findsOneWidget);
      expect(find.text('全部肌群'), findsOneWidget);
      expect(find.text('日期'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final actionFilter = find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButton<String?> &&
            widget.items?.any((item) => item.value == 'overflow-filter-2') ==
                true,
      );
      expect(actionFilter, findsOneWidget);
      await tester.tap(actionFilter);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(localizedExerciseName(exerciseNames[2])).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid selected muscle is cleared when its template disappears',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final createdAt = DateTime(2026, 10, 1);
      await repositories.exerciseTemplates.save(
        ExerciseTemplate(
          id: 'filter-back',
          name: '筛选背部动作',
          targetMuscleIds: const ['back'],
          createdAt: createdAt,
          updatedAt: createdAt,
        ),
      );

      await tester.pumpWidget(buildApp(repositories: repositories));
      await tester.pumpAndSettle();
      await tester.tap(find.text('训练'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('筛选训练记录'));
      await tester.pumpAndSettle();

      final muscleFilter = find.byWidgetPredicate(
        (widget) =>
            (widget is DropdownButton<String> &&
                widget.items?.any((item) => item.value == 'back') == true) ||
            (widget is DropdownButton<String?> &&
                widget.items?.any((item) => item.value == 'back') == true),
      );
      await tester.tap(muscleFilter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('背部').last);
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(DashboardPage)),
      );
      await repositories.exerciseTemplates.delete('filter-back');
      container.invalidate(exerciseTemplatesProvider);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('全部肌群'), findsOneWidget);
    },
  );

  testWidgets('direct workout setup adds an action before starting training', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repositories = FitnessRepositories.inMemory();
    final datasetExercise = ExerciseTemplate(
      id: 'exercise-dataset:0007',
      name: 'alternate lateral pulldown',
      targetMuscleIds: const ['lats', 'biceps'],
      createdAt: DateTime(2026, 10, 1),
      updatedAt: DateTime(2026, 10, 1),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
          exerciseDatasetProvider.overrideWith(
            (ref) async => [datasetExercise],
          ),
        ],
        child: const FitnessRecordApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('直接添加动作'));
    await tester.pumpAndSettle();
    await pumpUntilVisible(tester, find.text('本次训练'));
    expect(find.text('直接添加动作'), findsOneWidget);
    await tester.tap(find.text('动作库'));
    await tester.pumpAndSettle();
    expect(find.text('动作库暂为空，请从“全部动作”中添加。'), findsOneWidget);
    await tester.tap(find.text('全部动作'));
    await tester.pumpAndSettle();
    expect(find.text('交替侧向下拉'), findsOneWidget);
    await tester.tap(find.byTooltip('添加动作'));
    await tester.pumpAndSettle();
    expect(find.text('本次训练'), findsOneWidget);
    final setsField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == '组数',
    );
    final repsField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == '次数',
    );
    final weightField = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == '起始重量',
    );
    expect(setsField, findsOneWidget);
    expect(repsField, findsOneWidget);
    expect(weightField, findsOneWidget);
    await tester.enterText(setsField, '4');
    await tester.enterText(repsField, '8');
    await tester.enterText(weightField, '42.5');
    await tester.tap(find.textContaining('开始训练（1 个动作）'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('正在训练'), findsOneWidget);
    expect(find.text('42.5'), findsNWidgets(4));
    expect(find.text('8'), findsNWidgets(4));
  });

  testWidgets('completing a workout can pin it as a routine', (tester) async {
    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    final exercise = ExerciseTemplate(
      id: 'pin-test',
      name: '固定模板动作',
      targetMuscleIds: const ['back'],
      defaultSets: 1,
      defaultReps: 8,
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
        ],
        child: MaterialApp(
          home: ActiveWorkoutPage(
            exercises: [
              WorkoutRoutineExercise(
                exerciseSnapshot: exercise,
                defaultSets: 1,
                defaultReps: 8,
                defaultWeight: 40,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final checkFinder = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
    );
    await tester.tap(checkFinder);
    await tester.pump();
    await tester.tap(find.text('完成训练'));
    await tester.pumpAndSettle();
    expect(find.text('保存为分化计划'), findsOneWidget);

    await tester.tap(find.text('保存为分化计划'));
    await tester.pumpAndSettle();
    final routineNameField = find.byKey(const ValueKey('checkin-routine-name'));
    expect(routineNameField, findsOneWidget);
    await tester.enterText(routineNameField, '背部训练');
    await tester.tap(find.text('完成并保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('回到训练页'));
    await tester.pumpAndSettle();

    final routines = await repositories.workoutRoutineTemplates.list();
    expect(routines, hasLength(1));
    expect(routines.single.name, '背部训练');
    expect(routines.single.sourceSessionId, startsWith('active-'));
    expect(routines.single.exercises.single.defaultWeight, 40);
  });

  testWidgets('finishing a pushed workout returns to the previous page', (
    tester,
  ) async {
    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    final exercise = ExerciseTemplate(
      id: 'finish-exit-test',
      name: '结束出口动作',
      targetMuscleIds: const ['back'],
      defaultSets: 1,
      defaultReps: 8,
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ActiveWorkoutPage(
                      exercises: [
                        WorkoutRoutineExercise(
                          exerciseSnapshot: exercise,
                          defaultSets: 1,
                          defaultReps: 8,
                          defaultWeight: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                child: const Text('打开训练'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开训练'));
    await tester.pumpAndSettle();
    final checkFinder = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
    );
    await tester.tap(checkFinder);
    await tester.pump();
    await tester.tap(find.text('完成训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('跳过评分直接保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('回到训练页'));
    await tester.pumpAndSettle();

    expect(find.byType(ActiveWorkoutPage), findsNothing);
    expect(find.text('打开训练'), findsOneWidget);
  });

  testWidgets('pausing a workout saves a resumable paused session', (
    tester,
  ) async {
    final repositories = FitnessRepositories.inMemory();
    final exercise = ExerciseTemplate(
      id: 'pause-test',
      name: '暂停训练动作',
      targetMuscleIds: const ['back'],
      defaultSets: 1,
      defaultReps: 8,
      createdAt: DateTime(2026, 10, 1),
      updatedAt: DateTime(2026, 10, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ActiveWorkoutPage(
                    exercises: [
                      WorkoutRoutineExercise(
                        exerciseSnapshot: exercise,
                        defaultSets: 1,
                        defaultReps: 8,
                        defaultWeight: 20,
                      ),
                    ],
                  ),
                ),
              ),
              child: const Text('打开暂停测试'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('打开暂停测试'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('暂停'));
    await tester.pumpAndSettle();

    final sessions = await repositories.workoutSessions.list();
    expect(sessions, hasLength(1));
    expect(sessions.single.status, 'paused');
    expect(sessions.single.endedAt, isNull);
    expect(find.byType(ActiveWorkoutPage), findsNothing);
  });

  testWidgets(
    'dragging the first workout action down pushes the target action up',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      final createdAt = DateTime(2026, 10, 1);
      final first = ExerciseTemplate(
        id: 'drag-first',
        name: '拖动动作一',
        targetMuscleIds: const ['back'],
        defaultSets: 1,
        defaultReps: 8,
        createdAt: createdAt,
        updatedAt: createdAt,
      );
      final second = ExerciseTemplate(
        id: 'drag-second',
        name: '拖动动作二',
        targetMuscleIds: const ['back'],
        defaultSets: 1,
        defaultReps: 8,
        createdAt: createdAt,
        updatedAt: createdAt,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
          ],
          child: MaterialApp(
            home: ActiveWorkoutPage(
              exercises: [
                WorkoutRoutineExercise(
                  exerciseSnapshot: first,
                  defaultSets: 1,
                  defaultReps: 8,
                ),
                WorkoutRoutineExercise(
                  exerciseSnapshot: second,
                  defaultSets: 1,
                  defaultReps: 8,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final firstTarget = find.byKey(
        const ValueKey('workout-action-drag-first'),
      );
      final secondTarget = find.byKey(
        const ValueKey('workout-action-drag-second'),
      );
      expect(firstTarget, findsOneWidget);
      expect(secondTarget, findsOneWidget);
      expect(
        tester.getTopLeft(firstTarget).dy,
        lessThan(tester.getTopLeft(secondTarget).dy),
      );

      final gesture = await tester.startGesture(tester.getCenter(firstTarget));
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveTo(tester.getCenter(secondTarget));
      await tester.pump();

      // The neighboring action should already have yielded its slot while
      // the pointer is hovering, before the drag is released.
      expect(
        tester.getTopLeft(secondTarget).dy,
        lessThan(tester.getTopLeft(firstTarget).dy),
      );

      await gesture.up();
      await tester.pumpAndSettle();

      final sessions = await repositories.workoutSessions.list();
      expect(sessions, hasLength(1));
      expect(sessions.single.exerciseOrder, ['drag-second', 'drag-first']);
    },
  );

  testWidgets('workout trash target stays a rounded square while dragging', (
    tester,
  ) async {
    final createdAt = DateTime(2026, 10, 1);
    ExerciseTemplate exercise(String id, String name) => ExerciseTemplate(
      id: id,
      name: name,
      targetMuscleIds: const ['back'],
      defaultSets: 1,
      defaultReps: 8,
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: ActiveWorkoutPage(
            exercises: [
              WorkoutRoutineExercise(
                exerciseSnapshot: exercise('trash-shape-first', '垃圾桶形状动作一'),
              ),
              WorkoutRoutineExercise(
                exerciseSnapshot: exercise('trash-shape-second', '垃圾桶形状动作二'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstTarget = find.byKey(
      const ValueKey('workout-action-trash-shape-first'),
    );
    final gesture = await tester.startGesture(tester.getCenter(firstTarget));
    await tester.pump(const Duration(milliseconds: 700));

    final trashTarget = find.byKey(const ValueKey('trash-target'));
    expect(trashTarget, findsOneWidget);
    final trashContainer = find.descendant(
      of: trashTarget,
      matching: find.byType(AnimatedContainer),
    );
    expect(trashContainer, findsOneWidget);
    expect(tester.getSize(trashContainer), const Size(58, 58));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('dragging a lower workout action upward persists the new order', (
    tester,
  ) async {
    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    final first = ExerciseTemplate(
      id: 'drag-up-first',
      name: '向上目标动作',
      targetMuscleIds: const ['back'],
      defaultSets: 1,
      defaultReps: 8,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
    final second = ExerciseTemplate(
      id: 'drag-up-second',
      name: '向上拖动动作',
      targetMuscleIds: const ['back'],
      defaultSets: 1,
      defaultReps: 8,
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
        ],
        child: MaterialApp(
          home: ActiveWorkoutPage(
            exercises: [
              WorkoutRoutineExercise(exerciseSnapshot: first),
              WorkoutRoutineExercise(exerciseSnapshot: second),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstTarget = find.byKey(
      const ValueKey('workout-action-drag-up-first'),
    );
    final secondTarget = find.byKey(
      const ValueKey('workout-action-drag-up-second'),
    );
    final gesture = await tester.startGesture(tester.getCenter(secondTarget));
    await tester.pump(const Duration(milliseconds: 700));
    await gesture.moveTo(tester.getCenter(firstTarget));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final sessions = await repositories.workoutSessions.list();
    expect(sessions, hasLength(1));
    expect(sessions.single.exerciseOrder, ['drag-up-second', 'drag-up-first']);
  });

  testWidgets(
    'dragging an upper action past two neighbors keeps the final slot',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      final createdAt = DateTime(2026, 10, 1);
      ExerciseTemplate exercise(String id, String name) => ExerciseTemplate(
        id: id,
        name: name,
        targetMuscleIds: const ['back'],
        defaultSets: 1,
        defaultReps: 8,
        createdAt: createdAt,
        updatedAt: createdAt,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
          ],
          child: MaterialApp(
            home: ActiveWorkoutPage(
              exercises: [
                for (final item in [
                  exercise('drag-past-a', '拖动动作 A'),
                  exercise('drag-past-b', '拖动动作 B'),
                  exercise('drag-past-c', '拖动动作 C'),
                ])
                  WorkoutRoutineExercise(exerciseSnapshot: item),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final first = find.byKey(const ValueKey('workout-action-drag-past-a'));
      final third = find.byKey(const ValueKey('workout-action-drag-past-c'));
      final gesture = await tester.startGesture(tester.getCenter(first));
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveTo(tester.getCenter(third));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      final sessions = await repositories.workoutSessions.list();
      expect(sessions, hasLength(1));
      expect(sessions.single.exerciseOrder, [
        'drag-past-b',
        'drag-past-c',
        'drag-past-a',
      ]);
    },
  );

  testWidgets(
    'resuming a paused session preserves its id and can complete it',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      final exercise = ExerciseTemplate(
        id: 'resume-test',
        name: '恢复训练动作',
        targetMuscleIds: const ['back'],
        defaultSets: 1,
        defaultReps: 8,
        createdAt: DateTime(2026, 10, 1),
        updatedAt: DateTime(2026, 10, 1),
      );
      final startedAt = DateTime(2026, 10, 4, 9);
      final paused = WorkoutSession(
        id: 'resume-session',
        startedAt: startedAt,
        status: 'paused',
        exerciseOrder: const ['resume-test'],
        sets: const [
          ExerciseSet(
            id: 'resume-set',
            exerciseId: 'resume-test',
            setIndex: 0,
            reps: 8,
            weight: 20,
          ),
        ],
      );
      await repositories.workoutSessions.save(paused);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
          ],
          child: MaterialApp(
            home: ActiveWorkoutPage(
              exercises: [
                WorkoutRoutineExercise(
                  exerciseSnapshot: exercise,
                  defaultSets: 3,
                  defaultReps: 12,
                  defaultWeight: 0,
                ),
              ],
              existingSession: paused,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('正在训练'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      final checkFinder = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('set-check-'),
      );
      await tester.tap(checkFinder);
      await tester.pump();
      await tester.tap(find.text('完成训练'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('跳过评分直接保存'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('回到训练页'));
      await tester.pumpAndSettle();

      final sessions = await repositories.workoutSessions.list();
      expect(sessions, hasLength(1));
      expect(sessions.single.id, 'resume-session');
      expect(sessions.single.status, 'completed');
      expect(sessions.single.endedAt, isNotNull);
    },
  );

  testWidgets('saved routine can be selected from the workout tab', (
    tester,
  ) async {
    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    final exercise = ExerciseTemplate(
      id: 'routine-start-test',
      name: '模板动作',
      targetMuscleIds: const ['pectorals'],
      defaultSets: 2,
      defaultReps: 10,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
    await repositories.workoutRoutineTemplates.save(
      WorkoutRoutineTemplate(
        id: 'routine-start',
        name: '胸部训练',
        sourceSessionId: 'completed-session',
        exercises: [
          WorkoutRoutineExercise(
            exerciseSnapshot: exercise,
            defaultSets: 2,
            defaultReps: 8,
            defaultWeight: 50,
          ),
        ],
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    await tester.pumpWidget(buildApp(repositories: repositories));
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('使用训练模板（1）'));
    await tester.pumpAndSettle();
    expect(find.text('胸部训练'), findsOneWidget);
    await tester.tap(find.text('胸部训练'));
    await tester.pumpAndSettle();

    expect(find.byType(ActiveWorkoutPage), findsOneWidget);
    expect(find.text('正在训练'), findsOneWidget);
    expect(find.text('50.0'), findsNWidgets(2));
  });

  testWidgets('saved actions are quick picks in direct workout setup', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repositories = FitnessRepositories.inMemory();
    final createdAt = DateTime(2026, 10, 1);
    await repositories.exerciseTemplates.save(
      ExerciseTemplate(
        id: 'saved-bench',
        name: 'barbell bench press',
        targetMuscleIds: const ['pectorals'],
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fitnessRepositoriesProvider.overrideWithValue(repositories),
          exerciseDatasetProvider.overrideWith((ref) async => const []),
        ],
        child: const FitnessRecordApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('训练'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('直接添加动作'));
    await tester.pumpAndSettle();
    await pumpUntilVisible(tester, find.text('本次训练'));
    expect(find.text('动作库'), findsOneWidget);
    await tester.tap(find.text('动作库'));
    await tester.pumpAndSettle();
    expect(find.text('杠铃卧推'), findsOneWidget);
    expect(find.text('1 个过去使用过的动作'), findsOneWidget);
    await tester.tap(find.byTooltip('添加动作'));
    await tester.pumpAndSettle();
    expect(find.text('已添加 1 个动作，可调整组数、次数和重量。'), findsOneWidget);
    expect(find.text('开始训练（1 个动作）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history statistics exposes the personal record section', (
    tester,
  ) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('历史').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(find.text('个人纪录（PR）'), findsOneWidget);
  });
}
