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
import 'package:ironlog/features/analytics/presentation/history_calendar_section.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/home/home_page.dart';
import 'package:ironlog/features/settings/settings_page.dart';
import 'package:ironlog/features/workout/presentation/active_workout_page.dart';

void main() {
  testWidgets(
    'SettingsPage removes redundant 训练提醒 toggle and titles section 数据备份与导入',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repos = FitnessRepositories.inMemory();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [fitnessRepositoriesProvider.overrideWithValue(repos)],
          child: MaterialApp(theme: AppTheme.dark(), home: const SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('数据备份与导入'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('数据备份与导入'), findsOneWidget);
      expect(find.text('训练提醒'), findsNothing);
      expect(find.text('关闭时仍可正常记录训练'), findsNothing);
    },
  );

  testWidgets(
    'ActiveWorkoutPage auto-saves immediately on launch and flushes on app pause/background kill',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repos = FitnessRepositories.inMemory();
      final now = DateTime.utc(2026, 12, 25, 12, 0);
      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: now,
        updatedAt: now,
      );
      await repos.exerciseTemplates.save(bench);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repos),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: ActiveWorkoutPage(
              exercises: [
                WorkoutRoutineExercise(
                  exerciseSnapshot: bench,
                  defaultSets: 3,
                  defaultReps: 10,
                  defaultWeight: 60,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Auto-saved right on workout start even before checking any set.
      final initialSaved = await repos.workoutSessions.list();
      expect(initialSaved, hasLength(1));
      expect(initialSaved.single.isInProgress, isTrue);
      expect(initialSaved.single.isUnfinished, isTrue);

      // Edit weight (debounced 300ms) and immediately simulate OS background / swipe kill
      final weightField = find.byWidgetPredicate(
        (w) =>
            w is TextField && (w.decoration?.labelText?.contains('kg') ?? false),
      );
      await tester.enterText(weightField.first, '72.5');
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      final flushed = await repos.workoutSessions.list();
      expect(flushed, hasLength(1));
      expect(flushed.single.isInProgress, isTrue);
      // Weight change immediately flushed before 300ms debounce elapsed!
      expect(flushed.single.sets.first.weight, closeTo(72.5, 0.01));
    },
  );

  testWidgets(
    'Interrupted active workout exposes 继续训练 entry in Home 最近训练 and Data page',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repos = FitnessRepositories.inMemory();
      final now = DateTime.now();
      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      );
      final killedSession = WorkoutSession(
        id: 'active-killed-1',
        startedAt: now.toUtc(),
        status: 'active',
        exerciseOrder: [bench.id],
        sets: const [
          ExerciseSet(
            id: 's1',
            exerciseId: 'talktofit:barbell-bench-press',
            setIndex: 0,
            reps: 10,
            weight: 80,
            completed: true,
          ),
          ExerciseSet(
            id: 's2',
            exerciseId: 'talktofit:barbell-bench-press',
            setIndex: 1,
            reps: 10,
            weight: 80,
            completed: false,
          ),
        ],
      );
      await repos.exerciseTemplates.save(bench);
      await repos.workoutSessions.save(killedSession);

      WorkoutSession? resumedFromHome;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repos),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: HomePage(
                onExploreMuscle: (_) {},
                onResumePausedSession: (s) => resumedFromHome = s,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to 最近训练 and tap 继续训练 directly on the killed active session.
      final recentResumeBtn = find.byKey(
        const Key('recent-resume-active-killed-1'),
      );
      await tester.scrollUntilVisible(
        recentResumeBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('进行中 · 已自动保存'), findsOneWidget);
      expect(recentResumeBtn, findsOneWidget);

      await tester.tap(recentResumeBtn);
      await tester.pumpAndSettle();
      expect(resumedFromHome?.id, 'active-killed-1');

      // Data page (HistoryCalendarSection) also renders inline 继续训练 button!
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repos),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const Scaffold(body: HistoryCalendarSection()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dataResumeBtn = find.byKey(
        const Key('history-card-resume-active-killed-1'),
      );
      await tester.scrollUntilVisible(
        dataResumeBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(dataResumeBtn, findsOneWidget);
    },
  );
}
