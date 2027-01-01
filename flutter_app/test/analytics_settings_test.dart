import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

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
import 'package:ironlog/features/settings/about_author_page.dart';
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
  _FakePlatformExportService({
    PlatformFileSaveResult? nextSaveResult,
    PlatformFilePickResult? nextPickResult,
  }) : _nextSaveResult =
           nextSaveResult ??
           const PlatformFileSaveResult(
             status: PlatformFileSaveStatus.saved,
             fileName: 'mock-saved-file',
           ),
       _nextPickResult =
           nextPickResult ??
           const PlatformFilePickResult(
             status: PlatformFilePickStatus.cancelled,
           );

  final PlatformFileSaveResult _nextSaveResult;
  PlatformFilePickResult _nextPickResult;

  String? lastFileName;
  String? lastContent;
  String? lastMimeType;

  int saveCallCount = 0;
  String? lastSavedFileName;
  String? lastSavedContent;
  String? lastSavedMimeType;

  int gallerySaveCallCount = 0;
  String? lastGalleryFileName;
  Uint8List? lastGalleryBytes;

  int pickCallCount = 0;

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

  @override
  Future<PlatformFileSaveResult> saveTextFile({
    required String fileName,
    required String content,
    required String mimeType,
  }) async {
    saveCallCount += 1;
    lastSavedFileName = fileName;
    lastSavedContent = content;
    lastSavedMimeType = mimeType;
    return _nextSaveResult;
  }

  @override
  Future<PlatformFileSaveResult> saveImageToGallery({
    required Uint8List bytes,
    required String fileName,
  }) async {
    gallerySaveCallCount += 1;
    lastGalleryFileName = fileName;
    lastGalleryBytes = bytes;
    return _nextSaveResult;
  }

  @override
  Future<PlatformFilePickResult> pickTextFile({
    List<String> mimeTypes = const [
      'application/json',
      'text/plain',
      'application/octet-stream',
    ],
  }) async {
    pickCallCount += 1;
    return _nextPickResult;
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
            platformExportServiceProvider.overrideWithValue(
              _FakePlatformExportService(
                nextPickResult: const PlatformFilePickResult(
                  status: PlatformFilePickStatus.unavailable,
                ),
              ),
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
      expect(find.text('90s'), findsWidgets);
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
      final mediaAutoChip = find.text('媒体通道自动');
      await tester.ensureVisible(mediaAutoChip);
      await tester.pumpAndSettle();
      await tester.tap(mediaAutoChip);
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

      // Export JSON backup via preview/share/copy action
      await tester.scrollUntilVisible(
        find.text('导出 JSON 备份'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('预览/分享/复制').first);
      await tester.pumpAndSettle();
      expect(find.text('JSON 备份预览'), findsOneWidget);
      await tester.tap(find.text('分享'));
      await tester.pumpAndSettle();
      expect(
        exportService.lastFileName,
        matches(RegExp(r'^ironlog-backup-\d{8}\.json$')),
      );
      expect(exportService.lastMimeType, 'application/json');
      expect(exportService.lastContent, contains('keep-ex'));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // Invalid JSON import via paste fallback preserves existing data
      await tester.tap(find.byTooltip('粘贴 JSON 文本导入'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '{invalid json');
      await tester.tap(find.text('校验并导入'));
      await tester.pumpAndSettle();
      expect(find.textContaining('导入失败'), findsOneWidget);
      expect(await repositories.exerciseTemplates.list(), hasLength(1));

      // Valid JSON import via paste fallback replaces repositories and restores settings atomically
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

      await tester.tap(find.byTooltip('粘贴 JSON 文本导入'));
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
        find.text('TalktoFit 3D (MIT) · gym3d (MIT) · Neon Motion UI (MIT)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('v2.2.1'), findsOneWidget);
      expect(
        find.text('TalktoFit 3D (MIT) · gym3d (MIT) · Neon Motion UI (MIT)'),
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
            platformExportServiceProvider.overrideWithValue(
              _FakePlatformExportService(
                nextPickResult: const PlatformFilePickResult(
                  status: PlatformFilePickStatus.unavailable,
                ),
              ),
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

      expect(find.text('杠铃卧推'), findsOneWidget);
      expect(find.text('修改训练'), findsOneWidget);
      expect(find.text('继续训练'), findsWidgets);

      // Tap 修改训练 -> opens ActiveWorkoutPage(editOnly: true), edit 自评 + lb weight
      await tester.tap(find.text('修改训练'));
      await tester.pumpAndSettle();
      expect(find.byType(ActiveWorkoutPage), findsOneWidget);
      expect(find.text('编辑模式 · 不触发计时'), findsOneWidget);

      await tester.tap(find.text('自评'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5 分').first);
      await tester.tap(find.text('4 分').last);
      await tester.tap(find.text('应用到本次修改'));
      await tester.pumpAndSettle();

      final weightField = find.byWidgetPredicate(
        (w) =>
            w is TextField && (w.decoration?.labelText?.contains('lb') ?? false),
      );
      await tester.enterText(weightField.first, '176.4');
      await tester.tap(find.text('保存修改'));
      await tester.pumpAndSettle();

      final saved = await repositories.workoutSessions.getById(
        'edit-paused-session',
      );
      expect(saved, isNotNull);
      expect(saved!.sleepQuality, 5);
      expect(saved.energyLevel, 4);
      expect(saved.sets.single.weight, closeTo(80.0, 0.1));

      // Re-open unified drawer from history card and tap 继续训练 -> launches live ActiveWorkoutPage
      await tester.tap(find.text('已暂停'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('继续训练').last);
      await tester.pumpAndSettle();

      expect(find.byType(ActiveWorkoutPage), findsOneWidget);
      expect(find.text('编辑模式 · 不触发计时'), findsNothing);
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
      expect(find.text('30s'), findsWidgets);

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

      // Warmup rest chip updates warmupRestSeconds (default 90s)
      expect(
        container.read(appSettingsProvider).requireValue.warmupRestSeconds,
        90,
      );
      final warmupChip = find.byKey(const ValueKey('settings-warmup-rest-120'));
      await tester.ensureVisible(warmupChip);
      await tester.pumpAndSettle();
      await tester.tap(warmupChip);
      await tester.pumpAndSettle();
      expect(
        container.read(appSettingsProvider).requireValue.warmupRestSeconds,
        120,
      );

      // Default CSV export saves directly to a local file
      await tester.scrollUntilVisible(
        find.text('导出 CSV'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('导出 CSV'));
      await tester.pumpAndSettle();
      expect(exportService.saveCallCount, 1);
      expect(
        exportService.lastSavedFileName,
        matches(RegExp(r'^ironlog-workouts-\d{8}\.csv$')),
      );
      expect(exportService.lastSavedMimeType, 'text/csv');
      expect(exportService.lastSavedContent, contains('csv-session'));
      expect(find.textContaining('已保存到本地文件：mock-saved-file'), findsOneWidget);

      // Trailing preview button still opens preview dialog and shares CSV
      final previewButtons = find.byTooltip('预览/分享/复制');
      expect(previewButtons, findsNWidgets(2));
      await tester.tap(previewButtons.last);
      await tester.pumpAndSettle();
      expect(find.text('CSV 导出预览'), findsOneWidget);
      await tester.tap(find.text('分享'));
      await tester.pumpAndSettle();
      expect(
        exportService.lastFileName,
        matches(RegExp(r'^ironlog-workouts-\d{8}\.csv$')),
      );
      expect(exportService.lastMimeType, 'text/csv');
      expect(exportService.lastContent, contains('csv-session'));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsPage default JSON export saves file and default JSON import picks, confirms, and restores data',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final incomingBundle = BackupCodec.createBundle(
        templates: [
          ExerciseTemplate(
            id: 'custom-hip-thrust',
            name: '杠铃臀推',
            bodyPart: 'upper legs',
            equipment: 'barbell',
            targetMuscleIds: const ['glutes', 'hamstrings'],
            createdAt: DateTime.utc(2026, 12, 14),
            updatedAt: DateTime.utc(2026, 12, 14),
          ),
        ],
        sessions: [
          WorkoutSession(
            id: 'picked-session',
            startedAt: DateTime.utc(2026, 12, 14, 9),
            endedAt: DateTime.utc(2026, 12, 14, 10),
            exerciseOrder: const ['exercise-dataset:0025'],
            sets: const [
              ExerciseSet(
                id: 'picked-set-1',
                exerciseId: 'exercise-dataset:0025',
                setIndex: 0,
                reps: 8,
                weight: 82.5,
                completed: true,
              ),
            ],
            sleepQuality: 5,
            energyLevel: 4,
          ),
        ],
        metrics: [
          BodyMetric(
            id: 'picked-weight',
            measuredAt: DateTime.utc(2026, 12, 14),
            type: BodyMetricType.weight,
            value: 74.2,
            unit: 'kg',
          ),
        ],
        settings: const AppSettings(
          weightUnit: WeightUnit.lb,
          defaultRestSeconds: 120,
        ).toJson(),
      );
      final encodedIncoming = '\uFEFF${BackupCodec.encodeJson(incomingBundle)}';
      final exportService = _FakePlatformExportService(
        nextSaveResult: const PlatformFileSaveResult(
          status: PlatformFileSaveStatus.saved,
          fileName: 'ironlog-backup-20261214.json',
        ),
        nextPickResult: PlatformFilePickResult(
          status: PlatformFilePickStatus.picked,
          fileName: 'migrated-workouts.json',
          content: encodedIncoming,
        ),
      );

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

      // Default JSON export invokes saveTextFile directly
      await tester.scrollUntilVisible(
        find.text('导入 JSON 备份'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('导出 JSON 备份'));
      await tester.pumpAndSettle();
      expect(exportService.saveCallCount, 1);
      expect(
        exportService.lastSavedFileName,
        matches(RegExp(r'^ironlog-backup-\d{8}\.json$')),
      );
      expect(exportService.lastSavedMimeType, 'application/json');
      expect(
        find.textContaining('已保存到本地文件：ironlog-backup-20261214.json'),
        findsOneWidget,
      );

      // Default JSON import invokes pickTextFile, confirms, and restores data
      await tester.tap(find.text('导入 JSON 备份'));
      await tester.pumpAndSettle();
      expect(exportService.pickCallCount, 1);
      expect(find.text('确认导入本地备份'), findsOneWidget);
      expect(find.text('文件：migrated-workouts.json'), findsOneWidget);
      expect(find.textContaining('1 个动作、1 次训练、0 个训练模板、1 条身体数据'), findsOneWidget);

      await tester.tap(find.text('确认导入'));
      await tester.pumpAndSettle();

      expect((await repositories.workoutSessions.list()).single.id, 'picked-session');
      expect((await repositories.bodyMetrics.list()).single.value, closeTo(74.2, 0.001));
      expect(
        container.read(appSettingsProvider).requireValue.weightUnit,
        WeightUnit.lb,
      );
      expect(
        container.read(appSettingsProvider).requireValue.defaultRestSeconds,
        120,
      );
      expect(find.textContaining('已导入 1 个动作、1 次训练'), findsOneWidget);

      // Invalid picked JSON reports error and keeps restored data intact
      exportService._nextPickResult = const PlatformFilePickResult(
        status: PlatformFilePickStatus.picked,
        fileName: 'broken.json',
        content: '{"backupVersion": 99}',
      );
      await tester.tap(find.text('导入 JSON 备份'));
      await tester.pumpAndSettle();
      expect(find.textContaining('导入失败：不支持的备份版本'), findsOneWidget);
      expect((await repositories.workoutSessions.list()).single.id, 'picked-session');

      // Cancelling confirmation leaves data untouched
      exportService._nextPickResult = PlatformFilePickResult(
        status: PlatformFilePickStatus.picked,
        fileName: 'cancelled.json',
        content: BackupCodec.encodeJson(
          BackupCodec.createBundle(
            templates: const [],
            sessions: const [],
            metrics: const [],
          ),
        ),
      );
      await tester.tap(find.text('导入 JSON 备份'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect((await repositories.workoutSessions.list()).single.id, 'picked-session');

      expect(tester.takeException(), isNull);
    },
  );

  test('AI data import guide JSON example decodes cleanly with BackupCodec', () {
    final guideFile = File('../docs/AI_DATA_IMPORT_GUIDE.md');
    expect(guideFile.existsSync(), isTrue);
    final markdown = guideFile.readAsStringSync();
    final match = RegExp(
      r'## 八、完整可直接导入的 JSON 示例[\s\S]*?```json\r?\n([\s\S]*?)\r?\n```',
    ).firstMatch(markdown);
    expect(match, isNotNull);

    final bundle = BackupCodec.decodeJson(match!.group(1)!);
    expect(bundle.backupVersion, 2);
    expect(bundle.exerciseTemplates, hasLength(1));
    expect(bundle.workoutSessions, hasLength(1));
    expect(bundle.workoutSessions.single.sets, hasLength(4));
    expect(bundle.bodyMetrics, hasLength(2));
    expect(bundle.workoutRoutineTemplates, hasLength(1));
  });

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
            platformExportServiceProvider.overrideWithValue(
              _FakePlatformExportService(
                nextPickResult: const PlatformFilePickResult(
                  status: PlatformFilePickStatus.unavailable,
                ),
              ),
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

  testWidgets(
    'HistoryCalendarSection switches months by swipe and opens bottom drawer with exercise cards and editOnly flow',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime.now();
      final dayInCurrentMonth = DateTime(now.year, now.month, math.min(now.day, 15));
      final bench = ExerciseTemplate(
        id: 'cal-bench',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      );
      await repositories.exerciseTemplates.save(bench);
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 'cal-day-session',
          startedAt: DateTime(
            dayInCurrentMonth.year,
            dayInCurrentMonth.month,
            dayInCurrentMonth.day,
            10,
            30,
          ).toUtc(),
          endedAt: DateTime(
            dayInCurrentMonth.year,
            dayInCurrentMonth.month,
            dayInCurrentMonth.day,
            11,
            30,
          ).toUtc(),
          status: 'completed',
          exerciseOrder: const ['cal-bench'],
          sets: const [
            ExerciseSet(
              id: 'cal-set-1',
              exerciseId: 'cal-bench',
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
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
            restAudioBridgeProvider.overrideWithValue(
              _RecordingRestAudioBridge(),
            ),
          ],
          child: const FitnessRecordApp(
            home: Scaffold(body: HistoryCalendarSection()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Swipe right to switch to previous month, then swipe left back
      final expectedPrev = DateTime(now.year, now.month - 1);
      final currentLabel = '${now.year}年${now.month}月';
      final prevLabel = '${expectedPrev.year}年${expectedPrev.month}月';
      expect(find.text(currentLabel), findsOneWidget);

      await tester.fling(
        find.byKey(ValueKey('cal-grid-${now.year}-${now.month}')),
        const Offset(500, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text(prevLabel), findsOneWidget);

      await tester.fling(
        find.byKey(
          ValueKey('cal-grid-${expectedPrev.year}-${expectedPrev.month}'),
        ),
        const Offset(-500, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text(currentLabel), findsOneWidget);

      // Tap day -> opens bottom drawer showing exercise cards & weight/volume
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('cal-grid-${now.year}-${now.month}')),
          matching: find.text('${dayInCurrentMonth.day}'),
        ).first,
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('总容量 800 kg'), findsOneWidget);
      expect(find.text('最高 80.0 kg'), findsOneWidget);
      expect(find.text('修改训练'), findsOneWidget);

      // Tap 修改训练 -> opens ActiveWorkoutPage(editOnly: true) without timer
      await tester.tap(find.text('修改训练'));
      await tester.pumpAndSettle();
      expect(find.byType(ActiveWorkoutPage), findsOneWidget);
      expect(find.text('编辑模式 · 不触发计时'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsPage opens AboutAuthorPage from about card',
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
              _RecordingRestAudioBridge(),
            ),
          ],
          child: const FitnessRecordApp(home: SettingsPage()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-about-author-tile')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-about-author-tile')));
      await tester.pumpAndSettle();

      expect(find.byType(AboutAuthorPage), findsOneWidget);
      expect(find.text('LERNEN814'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'OneRmSection filters peak and latest 1RM across history, 1M, 6M, 1Y, and custom months/years',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime.now();
      final ex = ExerciseTemplate(
        id: 'window-bench',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        createdAt: DateTime(2025, 1, 1),
        updatedAt: DateTime(2025, 1, 1),
      );
      await repositories.exerciseTemplates.save(ex);

      // 8 months ago: all-time peak (120kg x 1 = 120.0kg)
      final eightMonthsAgo = DateTime(now.year, now.month - 8, math.min(now.day, 28), 10);
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 's-8m',
          startedAt: eightMonthsAgo.toUtc(),
          endedAt: eightMonthsAgo.add(const Duration(minutes: 40)).toUtc(),
          status: 'completed',
          exerciseOrder: const ['window-bench'],
          sets: const [
            ExerciseSet(
              id: 'set-8m',
              exerciseId: 'window-bench',
              setIndex: 0,
              reps: 1,
              weight: 120,
              completed: true,
            ),
          ],
        ),
      );

      // 3 months ago: 6M/1Y peak (105kg x 1 = 105.0kg)
      final threeMonthsAgo = DateTime(now.year, now.month - 3, math.min(now.day, 28), 10);
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 's-3m',
          startedAt: threeMonthsAgo.toUtc(),
          endedAt: threeMonthsAgo.add(const Duration(minutes: 40)).toUtc(),
          status: 'completed',
          exerciseOrder: const ['window-bench'],
          sets: const [
            ExerciseSet(
              id: 'set-3m',
              exerciseId: 'window-bench',
              setIndex: 0,
              reps: 1,
              weight: 105,
              completed: true,
            ),
          ],
        ),
      );

      // 5 days ago: 1M peak/latest (90kg x 1 = 90.0kg)
      final fiveDaysAgo = now.subtract(const Duration(days: 5));
      await repositories.workoutSessions.save(
        WorkoutSession(
          id: 's-5d',
          startedAt: fiveDaysAgo.toUtc(),
          endedAt: fiveDaysAgo.add(const Duration(minutes: 40)).toUtc(),
          status: 'completed',
          exerciseOrder: const ['window-bench'],
          sets: const [
            ExerciseSet(
              id: 'set-5d',
              exerciseId: 'window-bench',
              setIndex: 0,
              reps: 1,
              weight: 90,
              completed: true,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [ex]),
          ],
          child: const FitnessRecordApp(
            home: Scaffold(body: AnalyticsTabPage(initialSegment: 1)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default: 历史巅峰 -> 120.0 kg
      expect(find.text('历史巅峰综合 1RM'), findsOneWidget);
      expect(find.text('120.0 kg'), findsWidgets);

      // 1 个月 -> 90.0 kg + all-time reference
      await tester.tap(find.byKey(const ValueKey('onerm-window-month1')));
      await tester.pumpAndSettle();
      expect(find.text('近 1 个月巅峰综合 1RM'), findsOneWidget);
      expect(find.text('90.0 kg'), findsWidgets);
      expect(find.text('历史总巅峰：120.0 kg'), findsOneWidget);

      // 半年 -> 105.0 kg, toggle 最近 -> 90.0 kg
      await tester.tap(find.byKey(const ValueKey('onerm-window-months6')));
      await tester.pumpAndSettle();
      expect(find.text('近半年巅峰综合 1RM'), findsOneWidget);
      expect(find.text('105.0 kg'), findsWidgets);
      await tester.tap(find.text('最近'));
      await tester.pumpAndSettle();
      expect(find.text('近半年最近综合 1RM'), findsOneWidget);
      expect(find.text('90.0 kg'), findsWidgets);

      // 1 年 -> 120.0 kg
      await tester.tap(find.byKey(const ValueKey('onerm-window-year1')));
      await tester.pumpAndSettle();
      expect(find.text('近 1 年巅峰综合 1RM'), findsOneWidget);
      expect(find.text('120.0 kg'), findsWidgets);

      // 自定义 -> choose 2 个月 -> 90.0 kg (excludes 3m ago 105kg)
      await tester.tap(find.byKey(const ValueKey('onerm-window-custom')));
      await tester.pumpAndSettle();
      expect(find.text('自定义 1RM 时间范围'), findsOneWidget);
      await tester.tap(find.text('2 个月'));
      await tester.tap(find.text('应用时间段'));
      await tester.pumpAndSettle();
      expect(find.text('近 2 个月巅峰综合 1RM'), findsOneWidget);
      expect(find.text('90.0 kg'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
