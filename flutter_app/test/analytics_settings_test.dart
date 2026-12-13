// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_liquid_glasses/flutter_liquid_glasses.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/app.dart';
import 'package:ironlog/core/audio/rest_audio_service.dart';
import 'package:ironlog/core/export/backup_codec.dart';
import 'package:ironlog/core/export/platform_export_service.dart';
import 'package:ironlog/core/models/body_metric.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_routine_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/providers/export_providers.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/providers/settings_providers.dart';
import 'package:ironlog/core/settings/app_settings.dart';
import 'package:ironlog/core/settings/settings_store.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/core/ui/glass/glass_card.dart';
import 'package:ironlog/features/analytics/presentation/analytics_tab_page.dart';
import 'package:ironlog/features/analytics/presentation/body_weight_trends_section.dart';
import 'package:ironlog/features/analytics/presentation/history_calendar_section.dart';
import 'package:ironlog/features/analytics/presentation/one_rm_section.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/settings/settings_page.dart';
import 'package:ironlog/features/shell/app_shell_page.dart';
import 'package:ironlog/features/workout/presentation/active_workout_page.dart';

class _RecordingRestAudioBridge implements RestAudioBridge {
  _RecordingRestAudioBridge({this.headsetConnected = false});

  bool headsetConnected;
  final List<({RestAlertMode alertMode, bool vibrate})> previewCalls = [];
  int headsetProbeCount = 0;

  @override
  Future<bool> cancelRestTimer() async => true;

  @override
  Future<bool> isHeadsetConnected() async {
    headsetProbeCount += 1;
    return headsetConnected;
  }

  @override
  Future<bool> playPreviewCue({
    required RestAlertMode alertMode,
    required bool vibrate,
  }) async {
    previewCalls.add((alertMode: alertMode, vibrate: vibrate));
    return true;
  }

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

class _FakePlatformExportService extends PlatformExportService {
  _FakePlatformExportService();

  String? lastFileName;
  String? lastContent;
  String? lastMimeType;

  @override
  Future<PlatformExportStatus> shareText({
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    lastFileName = fileName;
    lastContent = content;
    lastMimeType = mimeType;
    return PlatformExportStatus.shared;
  }
}

class _FailingBackupRepositories extends FitnessRepositories {
  _FailingBackupRepositories()
    : super(
        exerciseTemplates: InMemoryCrudRepository<ExerciseTemplate>(
          (value) => value.id,
        ),
        workoutSessions: InMemoryCrudRepository<WorkoutSession>(
          (value) => value.id,
        ),
        workoutRoutineTemplates: InMemoryCrudRepository<WorkoutRoutineTemplate>(
          (value) => value.id,
        ),
        bodyMetrics: InMemoryCrudRepository<BodyMetric>((value) => value.id),
        settings: InMemorySettingsStore(),
      );

  @override
  Future<void> replaceBackup({
    required Iterable<ExerciseTemplate> templates,
    required Iterable<WorkoutSession> sessions,
    required Iterable<BodyMetric> metrics,
    Iterable<WorkoutRoutineTemplate> workoutRoutineTemplates = const [],
  }) async {
    throw StateError('disk write failed');
  }
}

void main() {
  testWidgets(
    'OneRmSection displays peak/latest 1RM, multi-set bonus chip, and all 5 formulas',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime(2026, 12, 10);
      final bench = ExerciseTemplate(
        id: 'bench-1rm',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: now,
        updatedAt: now,
      );
      await repositories.exerciseTemplates.save(bench);

      // Earlier session: 1x12 @ 80kg -> composite ~109.5kg
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'session-1x12',
          startedAt: DateTime(2026, 12, 1, 10),
          endedAt: DateTime(2026, 12, 1, 10, 40),
          status: 'completed',
          exerciseOrder: const ['bench-1rm'],
          sets: const [
            ExerciseSet(
              id: 's1',
              exerciseId: 'bench-1rm',
              setIndex: 0,
              reps: 12,
              weight: 80,
              completed: true,
            ),
          ],
        ),
      );

      // Latest/peak session: 5x12 @ 80kg -> composite ~114.8kg, bonus +5.3 kg
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'session-5x12',
          startedAt: DateTime(2026, 12, 8, 10),
          endedAt: DateTime(2026, 12, 8, 10, 50),
          status: 'completed',
          exerciseOrder: const ['bench-1rm'],
          sets: [
            for (var i = 0; i < 5; i++)
              ExerciseSet(
                id: 'f$i',
                exerciseId: 'bench-1rm',
                setIndex: i,
                reps: 12,
                weight: 80,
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
          child: const FitnessRecordApp(
            home: Scaffold(body: AnalyticsTabPage(initialSegment: 1)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OneRmSection), findsOneWidget);
      expect(find.text('114.8 kg'), findsWidgets);
      expect(find.textContaining('最近'), findsWidgets);
      expect(find.textContaining('+5.3 kg'), findsOneWidget);
      expect(find.textContaining('5×12@80kg'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text("O'Conner"),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Epley'), findsOneWidget);
      expect(find.text('Brzycki'), findsOneWidget);
      expect(find.text('Wathan'), findsOneWidget);
      expect(find.text('Lombardi'), findsOneWidget);
      expect(find.text("O'Conner"), findsOneWidget);
      expect(find.byType(GlassCard), findsWidgets);
      // No shader GlassSurface inside scrolling cards.
      expect(
        find.descendant(
          of: find.byType(OneRmSection),
          matching: find.byType(GlassSurface),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HistoryCalendarSection renders sleep/energy badges and swipe-deletes cleanly without Dismissible error',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime.now();
      await repositories.exerciseTemplates.save(
        ExerciseTemplate(
          id: 'hist-bench',
          name: 'barbell bench press',
          bodyPart: 'chest',
          targetMuscleIds: const ['pectorals'],
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'hist-session-1',
          startedAt: now,
          endedAt: now.add(const Duration(minutes: 45)),
          status: 'completed',
          sleepQuality: 4,
          energyLevel: 5,
          notes: '状态不错',
          exerciseOrder: const ['hist-bench'],
          sets: const [
            ExerciseSet(
              id: 'hs-1',
              exerciseId: 'hist-bench',
              setIndex: 0,
              reps: 10,
              weight: 80,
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
          child: const FitnessRecordApp(
            home: Scaffold(body: AnalyticsTabPage(initialSegment: 0)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HistoryCalendarSection), findsOneWidget);
      expect(find.text('睡眠 4/5'), findsOneWidget);
      expect(find.text('精力 5/5'), findsOneWidget);
      expect(find.textContaining('800 kg'), findsOneWidget);
      expect(find.textContaining('1 组'), findsWidgets);

      // No shader GlassSurface on repeating list cards.
      expect(
        find.descendant(
          of: find.byType(HistoryCalendarSection),
          matching: find.byType(GlassSurface),
        ),
        findsNothing,
      );

      final dismissibleFinder = find.byType(Dismissible);
      expect(dismissibleFinder, findsOneWidget);
      await tester.scrollUntilVisible(
        dismissibleFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.drag(dismissibleFinder, const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(Dismissible), findsNothing);
      expect(await repositories.workoutSessions.list(), isEmpty);
    },
  );

  testWidgets(
    'BodyWeightTrendsSection converts lb -> kg on save and AppShellPage jumps to weight trends',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      await repositories.settings.write(
        const AppSettings(weightUnit: WeightUnit.lb),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(
              _RecordingRestAudioBridge(),
            ),
          ],
          child: const FitnessRecordApp(home: AppShellPage()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Home's body weight card -> jumps directly to Analytics Tab -> 体重与趋势 segment.
      await tester.scrollUntilVisible(
        find.text('体重趋势'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('体重趋势'));
      await tester.pumpAndSettle();

      expect(find.byType(BodyWeightTrendsSection), findsOneWidget);
      expect(find.text('30 天'), findsOneWidget);
      expect(find.text('90 天'), findsOneWidget);
      expect(find.text('全部'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('body-weight-quick-input')),
        '176.4',
      );
      await tester.tap(find.byKey(const Key('body-weight-quick-save')));
      await tester.pumpAndSettle();

      final metrics = await repositories.bodyMetrics.list();
      expect(metrics, hasLength(1));
      expect(metrics.single.unit, 'kg');
      expect(metrics.single.value, closeTo(80.0, 0.1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsPage switches theme, unit, rest alert mode, tests audio preview, and exports/imports backup atomically',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final audioBridge = _RecordingRestAudioBridge(headsetConnected: false);
      final exportService = _FakePlatformExportService();

      await repositories.exerciseTemplates.save(
        ExerciseTemplate(
          id: 'keep-ex',
          name: '现有动作',
          createdAt: DateTime(2026, 12, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(audioBridge),
            platformExportServiceProvider.overrideWithValue(exportService),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const SettingsPage();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Headset state initially disconnected -> headphoneOnly message
      expect(find.text('未检测到耳机（当前仅震动模式）'), findsOneWidget);

      // Theme switching: 深色 -> 浅色 -> 跟随系统
      await tester.tap(find.text('深色'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.themeMode,
        'dark',
      );

      // Unit switching: lb
      await tester.tap(find.text('lb'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.weightUnit,
        WeightUnit.lb,
      );

      // Rest timer 30s steps: 90s -> +30s = 120s -> -30s = 90s
      expect(find.text('90s'), findsOneWidget);
      await tester.tap(find.text('+30s'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        120,
      );
      await tester.tap(find.text('-30s'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        90,
      );

      // RestAlertMode switching -> 媒体通道自动
      await tester.tap(find.text('媒体通道自动'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.restAlertMode,
        RestAlertMode.mediaAuto,
      );

      // Preview cue button refreshes headset status and triggers bridge
      audioBridge.headsetConnected = true;
      await tester.scrollUntilVisible(
        find.text('试听提示音'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('试听提示音'));
      await tester.pumpAndSettle();
      expect(audioBridge.previewCalls, hasLength(1));
      expect(
        audioBridge.previewCalls.single.alertMode,
        RestAlertMode.mediaAuto,
      );
      expect(find.text('已连接耳机，提示音仅从耳机播放'), findsOneWidget);

      // Even when headset is connected, vibrateOnly and silent show explicit status labels
      await tester.scrollUntilVisible(
        find.text('休息结束提示方式'),
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('仅震动'));
      await tester.pumpAndSettle();
      expect(find.text('仅震动提醒，不播放提示音'), findsOneWidget);

      await tester.tap(find.text('静音'));
      await tester.pumpAndSettle();
      expect(find.text('静音模式，不播放提示音'), findsOneWidget);

      await tester.tap(find.text('媒体通道自动'));
      await tester.pumpAndSettle();
      expect(find.text('已连接耳机，提示音仅从耳机播放'), findsOneWidget);

      // Export JSON backup
      await tester.scrollUntilVisible(
        find.text('导出 JSON 备份'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('导出 JSON 备份'));
      await tester.pumpAndSettle();
      expect(find.text('JSON 备份预览'), findsOneWidget);
      await tester.tap(find.text('分享'));
      await tester.pumpAndSettle();
      expect(exportService.lastFileName, 'fitness-backup.json');
      expect(exportService.lastMimeType, 'application/json');
      expect(exportService.lastContent, contains('keep-ex'));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // Invalid JSON import preserves existing data
      await tester.tap(find.text('导入 JSON 备份'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '{invalid json');
      await tester.tap(find.text('校验并导入'));
      await tester.pumpAndSettle();
      expect(find.textContaining('导入失败'), findsOneWidget);
      expect(await repositories.exerciseTemplates.list(), hasLength(1));

      // Valid JSON import replaces repositories and restores settings atomically
      final importBundle = BackupCodec.createBundle(
        templates: [
          ExerciseTemplate(
            id: 'imported-squat',
            name: 'barbell full squat',
            bodyPart: 'upper legs',
            targetMuscleIds: const ['quadriceps'],
            createdAt: DateTime.utc(2026, 12, 2),
            updatedAt: DateTime.utc(2026, 12, 2),
          ),
        ],
        sessions: [
          WorkoutSession(
            id: 'imported-session',
            startedAt: DateTime.utc(2026, 12, 2, 9),
            endedAt: DateTime.utc(2026, 12, 2, 10),
            status: 'completed',
            sleepQuality: 5,
            energyLevel: 4,
            sets: const [
              ExerciseSet(
                id: 'imp-s1',
                exerciseId: 'imported-squat',
                setIndex: 0,
                reps: 5,
                weight: 120,
                completed: true,
              ),
            ],
          ),
        ],
        metrics: [
          BodyMetric(
            id: 'imp-m1',
            measuredAt: DateTime.utc(2026, 12, 2, 8),
            type: BodyMetricType.weight,
            value: 76.5,
            unit: 'kg',
          ),
        ],
        settings: const AppSettings(
          themeMode: 'light',
          weightUnit: WeightUnit.kg,
          defaultRestSeconds: 150,
        ).toJson(),
      );
      final encodedImport = BackupCodec.encodeJson(importBundle);

      await tester.tap(find.text('导入 JSON 备份'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, encodedImport);
      await tester.tap(find.text('校验并导入'));
      await tester.pumpAndSettle();

      final restoredTemplates = await repositories.exerciseTemplates.list();
      expect(restoredTemplates, hasLength(1));
      expect(restoredTemplates.single.id, 'imported-squat');
      final restoredSessions = await repositories.workoutSessions.list();
      expect(restoredSessions, hasLength(1));
      expect(restoredSessions.single.id, 'imported-session');
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        150,
      );
      expect(
        container.read(appSettingsProvider).requireValue.weightUnit,
        WeightUnit.kg,
      );

      // About attribution and version
      await tester.scrollUntilVisible(
        find.text('© Gym visual - https://gymvisual.com/'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('v2.0.0'), findsOneWidget);
      expect(
        find.text('© Gym visual - https://gymvisual.com/'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HistoryCalendarSection detail sheet edits sleep/energy/sets in lb and resumes paused session',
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
      await repositories.exerciseTemplates.save(
        ExerciseTemplate(
          id: 'edit-bench',
          name: 'barbell bench press',
          bodyPart: 'chest',
          targetMuscleIds: const ['pectorals'],
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'edit-paused-session',
          startedAt: now,
          status: 'paused',
          exerciseOrder: const ['edit-bench'],
          sets: const [
            ExerciseSet(
              id: 'es-1',
              exerciseId: 'edit-bench',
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
            restAudioBridgeProvider.overrideWithValue(
              _RecordingRestAudioBridge(),
            ),
          ],
          child: const FitnessRecordApp(
            home: Scaffold(body: AnalyticsTabPage(initialSegment: 0)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('已暂停'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('已暂停'));
      await tester.pumpAndSettle();

      expect(find.text('训练详情与编辑'), findsOneWidget);
      expect(find.text('继续训练'), findsOneWidget);

      // Verify inline validation renders inside the modal sheet on invalid / non-finite weight
      final weightField = find.byWidgetPredicate(
        (w) =>
            w is TextField && (w.decoration?.labelText?.contains('lb') ?? false),
      );
      for (final invalidWeight in const ['-5', 'NaN', 'Infinity']) {
        await tester.enterText(weightField, invalidWeight);
        await tester.tap(find.text('保存修改'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('请填写有效的次数和重量。'),
          ),
          findsOneWidget,
          reason: 'Expected validation error for weight "$invalidWeight"',
        );
        expect(find.text('训练详情与编辑'), findsOneWidget);
      }

      // Update sleep=5, energy=4, and valid weight=176.4 lb -> 80 kg
      await tester.tap(find.byKey(const ValueKey('detail-sleep-5')));
      await tester.tap(find.byKey(const ValueKey('detail-energy-4')));
      await tester.enterText(weightField, '176.4');
      await tester.tap(find.text('保存修改'));
      await tester.pumpAndSettle();

      final saved = await repositories.workoutSessions.getById(
        'edit-paused-session',
      );
      expect(saved, isNotNull);
      expect(saved!.sleepQuality, 5);
      expect(saved.energyLevel, 4);
      expect(saved.sets.single.weight, closeTo(80.0, 0.1));

      // Re-open detail sheet and tap 继续训练 -> launches ActiveWorkoutPage
      await tester.tap(find.text('已暂停'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('继续训练'));
      await tester.pumpAndSettle();

      expect(find.byType(ActiveWorkoutPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsPage clamps defaultRestSeconds to 30..300 in 30s steps and exports CSV',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      await repositories.settings.write(
        const AppSettings(defaultRestSeconds: 60),
      );
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'csv-session',
          startedAt: DateTime.utc(2026, 12, 10, 9),
          endedAt: DateTime.utc(2026, 12, 10, 10),
          status: 'completed',
          sets: const [
            ExerciseSet(
              id: 'csv-s1',
              exerciseId: 'bench',
              setIndex: 0,
              reps: 10,
              weight: 80,
              completed: true,
            ),
          ],
        ),
      );
      final exportService = _FakePlatformExportService();

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(
              _RecordingRestAudioBridge(),
            ),
            platformExportServiceProvider.overrideWithValue(exportService),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const SettingsPage();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step down 60 -> 30 (clamped at 30)
      await tester.tap(find.text('-30s'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        30,
      );
      expect(find.text('30s'), findsOneWidget);

      // Tapping disabled -30s keeps 30s
      await tester.tap(find.text('-30s'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        30,
      );

      // Step up to 300s (9 taps of +30s from 30s)
      for (var i = 0; i < 9; i++) {
        await tester.tap(find.text('+30s'));
        await tester.pumpAndSettle();
      }
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        300,
      );
      expect(find.text('300s'), findsOneWidget);

      // Tapping disabled +30s keeps 300s
      await tester.tap(find.text('+30s'));
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        300,
      );

      // Export CSV
      await tester.scrollUntilVisible(
        find.text('导出 CSV'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('导出 CSV'));
      await tester.pumpAndSettle();
      expect(find.text('CSV 导出预览'), findsOneWidget);
      await tester.tap(find.text('分享'));
      await tester.pumpAndSettle();
      expect(exportService.lastFileName, 'workout-export.csv');
      expect(exportService.lastMimeType, 'text/csv');
      expect(exportService.lastContent, contains('csv-session'));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'BackupActions.importJson keeps AppSettings unchanged when replaceBackup fails',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = _FailingBackupRepositories();
      const initialSettings = AppSettings(
        themeMode: 'dark',
        weightUnit: WeightUnit.kg,
        defaultRestSeconds: 90,
      );
      await repositories.settings.write(initialSettings);

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => const []),
            restAudioBridgeProvider.overrideWithValue(
              _RecordingRestAudioBridge(),
            ),
          ],
          child: FitnessRecordApp(
            home: Builder(
              builder: (context) {
                container = ProviderScope.containerOf(context);
                return const SettingsPage();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final incomingBundle = BackupCodec.createBundle(
        templates: [
          ExerciseTemplate(
            id: 'fail-ex',
            name: '失败动作',
            createdAt: DateTime.utc(2026, 12, 5),
            updatedAt: DateTime.utc(2026, 12, 5),
          ),
        ],
        sessions: const [],
        metrics: const [],
        settings: const AppSettings(
          themeMode: 'light',
          weightUnit: WeightUnit.lb,
          defaultRestSeconds: 180,
        ).toJson(),
      );

      await tester.scrollUntilVisible(
        find.text('导入 JSON 备份'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('导入 JSON 备份'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        BackupCodec.encodeJson(incomingBundle),
      );
      await tester.tap(find.text('校验并导入'));
      await tester.pumpAndSettle();

      expect(find.textContaining('导入失败'), findsOneWidget);
      expect(container.read(appSettingsProvider).requireValue, initialSettings);
      expect(await repositories.settings.read(), initialSettings);
      expect(tester.takeException(), isNull);
    },
  );
}
