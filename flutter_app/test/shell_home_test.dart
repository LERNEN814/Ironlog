// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_liquid_glasses/flutter_liquid_glasses.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/app.dart';
import 'package:ironlog/core/audio/rest_audio_service.dart';
import 'package:ironlog/core/models/body_metric.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_routine_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/providers/settings_providers.dart';
import 'package:ironlog/core/settings/app_settings.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/core/ui/glass/glass_card.dart';
import 'package:ironlog/core/ui/glass/glass_nav_bar.dart';
import 'package:ironlog/core/ui/glass/iron_glass_surface.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/exercises/presentation/exercise_explorer_page.dart';
import 'package:ironlog/features/heatmap/domain/muscle_region.dart';
import 'package:ironlog/features/heatmap/presentation/widgets/muscle_heatmap.dart';
import 'package:ironlog/features/home/home_page.dart';
import 'package:ironlog/features/settings/about_author_page.dart';
import 'package:ironlog/features/shell/app_shell_page.dart';
import 'package:ironlog/features/workout/application/rest_timer_controller.dart';
import 'package:ironlog/features/workout/presentation/active_workout_page.dart';

void main() {
  testWidgets(
    'AppShellPage renders 4 floating glass nav items and switches tabs',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GlassNavBar), findsOneWidget);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(GlassCard), findsWidgets);
      // In headless test host, Impeller shader GlassSurface is never mounted.
      expect(find.byType(GlassSurface), findsNothing);

      final navFinder = find.byType(GlassNavBar);
      expect(
        find.descendant(of: navFinder, matching: find.text('首页')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navFinder, matching: find.text('训练')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navFinder, matching: find.text('动作')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: navFinder, matching: find.text('数据')),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(of: navFinder, matching: find.text('训练')),
      );
      await tester.pumpAndSettle();
      expect(find.text('训练中心'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navFinder, matching: find.text('动作')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ExerciseExplorerPage), findsOneWidget);

      await tester.tap(
        find.descendant(of: navFinder, matching: find.text('数据')),
      );
      await tester.pumpAndSettle();
      expect(find.text('数据中心'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navFinder, matching: find.text('首页')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MuscleHeatmap), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HomePage switches 7/14/30 day windows and tapping a muscle offers jump to filtered exercises',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime.now();

      final bench = ExerciseTemplate(
        id: 'ex-bench',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: now,
        updatedAt: now,
      );
      final squat = ExerciseTemplate(
        id: 'ex-squat',
        name: 'barbell full squat',
        bodyPart: 'upper legs',
        equipment: 'barbell',
        targetMuscleIds: const ['quadriceps'],
        createdAt: now,
        updatedAt: now,
      );
      await repositories.exerciseTemplates.save(bench);
      await repositories.exerciseTemplates.save(squat);

      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'session-10d-ago',
          startedAt: now.subtract(const Duration(days: 10)),
          endedAt: now
              .subtract(const Duration(days: 10))
              .add(const Duration(minutes: 45)),
          status: 'completed',
          exerciseOrder: const ['ex-bench'],
          sets: const [
            ExerciseSet(
              id: 's1',
              exerciseId: 'ex-bench',
              setIndex: 0,
              weight: 80,
              reps: 10,
              completed: true,
            ),
            ExerciseSet(
              id: 's2',
              exerciseId: 'ex-bench',
              setIndex: 1,
              weight: 80,
              reps: 10,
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
            restAudioBridgeProvider.overrideWithValue(
              const _NoopRestAudioBridge(),
            ),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Default 7-day window does not include session from 10 days ago.
      expect(find.text('7 天'), findsOneWidget);
      expect(find.text('14 天'), findsOneWidget);
      expect(find.text('30 天'), findsOneWidget);
      expect(find.text('自定义'), findsOneWidget);

      final initialHeatmap = tester.widget<MuscleHeatmap>(
        find.byType(MuscleHeatmap),
      );
      expect(initialHeatmap.scores['pectorals'] ?? 0, 0);
      expect(initialHeatmap.activeView, MuscleView.front);

      // Tap directly on the pectoral region center on the front heatmap.
      final pectoralRegion = muscleRegions.firstWhere(
        (r) => r.groupId == 'pectorals',
      );
      final heatmapRect = tester.getRect(
        find.descendant(
          of: find.byType(MuscleHeatmap),
          matching: find.byType(AspectRatio),
        ),
      );
      final pectoralCenter = Offset(
        heatmapRect.left +
            pectoralRegion.focus.dx *
                heatmapRect.width /
                MuscleRegion.designSize.width,
        heatmapRect.top +
            pectoralRegion.focus.dy *
                heatmapRect.height /
                MuscleRegion.designSize.height,
      );
      await tester.tapAt(pectoralCenter);
      await tester.pumpAndSettle();

      expect(find.text('胸大肌'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('去练该部位动作'), findsOneWidget);

      // Switch to 14-day window -> includes the 10-day-old session.
      await tester.tap(find.text('14 天'));
      await tester.pumpAndSettle();

      final heatmap14 = tester.widget<MuscleHeatmap>(
        find.byType(MuscleHeatmap),
      );
      expect(heatmap14.scores['pectorals'], greaterThan(0.0));
      expect(heatmap14.scores['pectorals'], lessThan(1.0));
      expect(find.text('0%'), findsNothing);

      // Switch to 30-day window -> still includes the 10-day-old session with
      // lower relative load against the wider 30-day physiological floor.
      await tester.tap(find.text('30 天'));
      await tester.pumpAndSettle();
      final heatmap30 = tester.widget<MuscleHeatmap>(
        find.byType(MuscleHeatmap),
      );
      expect(heatmap30.scores['pectorals'], greaterThan(0.0));
      expect(
        heatmap30.scores['pectorals']!,
        lessThan(heatmap14.scores['pectorals']!),
      );

      // Front/back toggle is removed; replaced by 负荷 / 恢复 toggle.
      expect(find.text('正面'), findsNothing);
      expect(find.text('背面'), findsNothing);
      expect(find.byKey(const Key('heatmap-mode-toggle')), findsOneWidget);

      await tester.tap(find.text('恢复'));
      await tester.pumpAndSettle();
      expect(find.text('肌肉恢复进度'), findsOneWidget);
      expect(find.byKey(const Key('home-body-recovery-map')), findsOneWidget);
      expect(find.textContaining('整体恢复'), findsOneWidget);

      await tester.tap(find.text('负荷'));
      await tester.pumpAndSettle();
      expect(find.text('肌肉负荷热力图'), findsOneWidget);

      // Jump directly to exercises filtered by pectorals.
      await tester.tap(find.text('去练该部位动作'));
      await tester.pumpAndSettle();

      final explorer = tester.widget<ExerciseExplorerPage>(
        find.byType(ExerciseExplorerPage),
      );
      expect(explorer.initialMuscleFilter, 'pectorals');
      expect(find.text('杠铃卧推'), findsOneWidget);
      expect(find.text('杠铃深蹲'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HomePage displays QuickStartStrip, RecentSummaryCards in user WeightUnit, and floating rest pill',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      await repositories.settings.write(
        const AppSettings(weightUnit: WeightUnit.lb),
      );
      final now = DateTime.now();

      await repositories.workoutRoutineTemplates.save(
        WorkoutRoutineTemplate(
          id: 'routine-push',
          name: '推日分化',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'paused-1',
          startedAt: now.subtract(const Duration(hours: 2)),
          status: 'paused',
          sets: const [
            ExerciseSet(
              id: 'p1',
              exerciseId: 'ex-bench',
              setIndex: 0,
              weight: 60,
              reps: 10,
              completed: true,
            ),
            ExerciseSet(
              id: 'p2',
              exerciseId: 'ex-bench',
              setIndex: 1,
              weight: 80,
              reps: 8,
              completed: false,
            ),
          ],
        ),
      );

      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'done-1',
          startedAt: now.subtract(const Duration(days: 1)),
          endedAt: now
              .subtract(const Duration(days: 1))
              .add(const Duration(minutes: 50)),
          status: 'completed',
          sleepQuality: 4,
          energyLevel: 5,
          sets: const [
            ExerciseSet(
              id: 'd1',
              exerciseId: 'ex-bench',
              setIndex: 0,
              weight: 100,
              reps: 10,
              completed: true,
            ),
          ],
        ),
      );

      await repositories.bodyMetrics.save(
        BodyMetric(
          id: 'w1',
          measuredAt: now.subtract(const Duration(days: 3)),
          type: BodyMetricType.weight,
          value: 74.0,
          unit: 'kg',
        ),
      );
      await repositories.bodyMetrics.save(
        BodyMetric(
          id: 'w2',
          measuredAt: now.subtract(const Duration(days: 1)),
          type: BodyMetricType.weight,
          value: 75.0,
          unit: 'kg',
        ),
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
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      // QuickStartStrip: paused banner, free workout CTA, routine chip.
      expect(find.text('继续训练'), findsOneWidget);
      expect(find.text('自由开始训练'), findsOneWidget);
      expect(find.text('推日分化'), findsOneWidget);

      // Scroll down to RecentSummaryCards and verify volume in lb (1000 * 2.2046226218 = 2205 lb),
      // sleep/energy badges, and body weight in lb (165.3 lb, +2.2 lb).
      await tester.scrollUntilVisible(
        find.textContaining('2205 lb'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('2205 lb'), findsOneWidget);
      expect(find.text('睡眠 4/5'), findsOneWidget);
      expect(find.text('精力 5/5'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('165.3 lb'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('165.3 lb'), findsOneWidget);
      expect(find.text('+2.2 lb'), findsOneWidget);

      // Scroll back to top and verify Settings gear opens placeholder sheet.
      await tester.scrollUntilVisible(
        find.byKey(const Key('home-settings-button')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final settingsButton = find.byKey(const Key('home-settings-button'));
      expect(settingsButton, findsOneWidget);
      await tester.tap(settingsButton);
      await tester.pumpAndSettle();
      expect(find.text('设置'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Start rest timer and verify floating status pill renders above GlassNavBar
      // and HomePage expands its bottom spacer so RecentSummaryCards clears it.
      final homeScrollable = find
          .descendant(
            of: find.byType(HomePage),
            matching: find.byType(Scrollable),
          )
          .first;
      final spacerFinder = find.descendant(
        of: find.byType(HomePage),
        matching: find.byKey(const Key('home-bottom-spacer')),
      );
      await tester.scrollUntilVisible(
        spacerFinder,
        200,
        scrollable: homeScrollable,
      );
      await tester.pumpAndSettle();
      expect(spacerFinder, findsOneWidget);
      final idleSpacerHeight = tester.getSize(spacerFinder).height;
      expect(idleSpacerHeight, 112);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AppShellPage)),
      );
      await container.read(restTimerProvider.notifier).start(90);
      await tester.pump();

      expect(find.text('组间休息'), findsOneWidget);
      expect(find.text('01:30'), findsOneWidget);
      final runningSpacerHeight = tester.getSize(spacerFinder).height;
      expect(runningSpacerHeight, greaterThanOrEqualTo(176));

      // Scroll all the way to the bottom and verify RecentSummaryCards clears RestTimerCapsule.
      await tester.drag(homeScrollable, const Offset(0, -400));
      await tester.pump();
      final cardRect = tester.getRect(find.text('体重趋势'));
      final restCapsuleRect = tester.getRect(find.text('组间休息'));
      expect(cardRect.bottom, lessThan(restCapsuleRect.top));

      expect(
        find.byWidgetPredicate(
          (w) => w is IronGlassSurface && w.tier == IronGlassTier.floating,
        ),
        findsWidgets,
      );

      // Clean up running timer via skip icon button on the floating rest pill.
      await tester.tap(find.byTooltip('跳过休息'));
      await tester.pumpAndSettle();
      expect(find.text('组间休息'), findsNothing);

      // Tapping body-weight card navigates to Analytics tab (Tab 3).
      await tester.scrollUntilVisible(
        find.text('体重趋势'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('体重趋势'));
      await tester.pumpAndSettle();
      expect(find.text('数据中心'), findsOneWidget);

      // Return to Home and verify tapping 继续训练 resumes into ActiveWorkoutPage.
      await tester.tap(
        find.descendant(
          of: find.byType(GlassNavBar),
          matching: find.text('首页'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('继续训练').first,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('继续训练').first);
      await tester.pumpAndSettle();
      expect(find.byType(ActiveWorkoutPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FitnessRecordApp honors AppSettings.themeMode light, dark, and system',
    (tester) async {
      final repositories = FitnessRepositories.inMemory();
      await repositories.settings.write(const AppSettings(themeMode: 'light'));

      await tester.pumpWidget(
        buildApp(repositories: repositories, home: const _ThemeProbe()),
      );
      await tester.pumpAndSettle();

      var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);
      expect(
        Theme.of(tester.element(find.byType(_ThemeProbe))).brightness,
        Brightness.light,
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(_ThemeProbe)),
      );
      final current = container.read(appSettingsProvider).requireValue;
      await container
          .read(appSettingsProvider.notifier)
          .setThemeMode(current, 'dark');
      await tester.pumpAndSettle();

      app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
      expect(
        Theme.of(tester.element(find.byType(_ThemeProbe))).brightness,
        Brightness.dark,
      );

      await container
          .read(appSettingsProvider.notifier)
          .setThemeMode(
            container.read(appSettingsProvider).requireValue,
            'system',
          );
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpAndSettle();

      app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.system);
      expect(
        Theme.of(tester.element(find.byType(_ThemeProbe))).brightness,
        Brightness.dark,
      );

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(_ThemeProbe))).brightness,
        Brightness.light,
      );
    },
  );

  testWidgets(
    'Clearing muscle filter in ExerciseExplorerPage allows re-filtering same muscle from HomePage',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime(2026, 12, 10);
      await repositories.exerciseTemplates.save(
        ExerciseTemplate(
          id: 'ex-bench-repeat',
          name: 'barbell bench press',
          bodyPart: 'chest',
          equipment: 'barbell',
          targetMuscleIds: const ['pectorals'],
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repositories.exerciseTemplates.save(
        ExerciseTemplate(
          id: 'ex-squat-repeat',
          name: 'barbell full squat',
          bodyPart: 'upper legs',
          equipment: 'barbell',
          targetMuscleIds: const ['quadriceps'],
          createdAt: now,
          updatedAt: now,
        ),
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
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      final pectoralRegion = muscleRegions.firstWhere(
        (r) => r.groupId == 'pectorals',
      );
      final heatmapRect = tester.getRect(
        find.descendant(
          of: find.byType(MuscleHeatmap),
          matching: find.byType(AspectRatio),
        ),
      );
      final pectoralCenter = Offset(
        heatmapRect.left +
            pectoralRegion.focus.dx *
                heatmapRect.width /
                MuscleRegion.designSize.width,
        heatmapRect.top +
            pectoralRegion.focus.dy *
                heatmapRect.height /
                MuscleRegion.designSize.height,
      );

      // 1. Tap pectorals on Home -> jump to Explorer filtered to pectorals.
      await tester.tapAt(pectoralCenter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('去练该部位动作'));
      await tester.pumpAndSettle();

      expect(find.byType(InputChip), findsOneWidget);
      expect(find.text('杠铃卧推'), findsOneWidget);
      expect(find.text('杠铃深蹲'), findsNothing);

      // 2. Clear filter chip in Explorer -> both exercises visible.
      await tester.tap(
        find.descendant(
          of: find.byType(InputChip),
          matching: find.byType(Icon),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsNothing);
      expect(find.text('杠铃卧推'), findsOneWidget);
      expect(find.text('杠铃深蹲'), findsOneWidget);

      // 3. Return to Home -> tap pectorals (toggles off then back on) -> jump to Explorer -> pectorals active again.
      await tester.tap(
        find.descendant(
          of: find.byType(GlassNavBar),
          matching: find.text('首页'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tapAt(pectoralCenter);
      await tester.pumpAndSettle();
      if (find.text('去练该部位动作').evaluate().isEmpty) {
        await tester.tapAt(pectoralCenter);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('去练该部位动作'));
      await tester.pumpAndSettle();

      final explorer = tester.widget<ExerciseExplorerPage>(
        find.byType(ExerciseExplorerPage),
      );
      expect(explorer.initialMuscleFilter, 'pectorals');
      expect(find.byType(InputChip), findsOneWidget);
      expect(find.text('杠铃卧推'), findsOneWidget);
      expect(find.text('杠铃深蹲'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HomePage top-left IronLog title navigates to AboutAuthorPage',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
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
            home: Scaffold(
              body: HomePage(onExploreMuscle: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home-about-author-button')));
      await tester.pumpAndSettle();

      expect(find.byType(AboutAuthorPage), findsOneWidget);
      expect(find.text('LERNEN814'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _ThemeProbe extends StatelessWidget {
  const _ThemeProbe();

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.shrink());
}

class _NoopRestAudioBridge implements RestAudioBridge {
  const _NoopRestAudioBridge();

  @override
  Future<bool> cancelRestTimer() async => false;

  @override
  Future<bool> isHeadsetConnected() async => false;

  @override
  Future<bool> playPreviewCue({
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => false;

  @override
  Future<bool> startRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => false;

  @override
  Future<bool> updateRestTimer({
    required DateTime endTimeUtc,
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async => false;
}
