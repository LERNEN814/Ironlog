import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ironlog/core/export/platform_export_service.dart';
import 'package:ironlog/core/models/domain_enums.dart';
import 'package:ironlog/core/models/exercise_set.dart';
import 'package:ironlog/core/models/exercise_template.dart';
import 'package:ironlog/core/models/workout_routine_template.dart';
import 'package:ironlog/core/models/workout_session.dart';
import 'package:ironlog/core/providers/export_providers.dart';
import 'package:ironlog/core/providers/repository_providers.dart';
import 'package:ironlog/core/storage/repositories.dart';
import 'package:ironlog/core/theme/app_theme.dart';
import 'package:ironlog/features/analytics/presentation/history_calendar_section.dart';
import 'package:ironlog/features/analytics/presentation/workout_share_poster.dart';
import 'package:ironlog/features/exercises/data/exercise_catalog.dart';
import 'package:ironlog/features/exercises/data/exercise_dataset_loader.dart';
import 'package:ironlog/features/exercises/presentation/exercise_media_stage.dart';
import 'package:ironlog/features/workout/presentation/active_workout_page.dart';

class _RecordingGalleryExportService extends PlatformExportService {
  _RecordingGalleryExportService();

  int callCount = 0;
  String? lastFileName;
  Uint8List? lastBytes;

  @override
  Future<PlatformFileSaveResult> saveImageToGallery({
    required Uint8List bytes,
    required String fileName,
  }) async {
    callCount += 1;
    lastFileName = fileName;
    lastBytes = bytes;
    return const PlatformFileSaveResult(
      status: PlatformFileSaveStatus.saved,
      fileName: 'ironlog-workout.png',
    );
  }
}

void main() {
  test('talktofitThumbAssetPath resolves direct and legacy alias clip IDs', () {
    final now = DateTime.utc(2026, 12, 20);
    final direct = ExerciseTemplate(
      id: 'talktofit:barbell-bench-press',
      name: 'Barbell Bench Press',
      mediaGifPath: 'talktofit:barbell-bench-press',
      createdAt: now,
      updatedAt: now,
    );
    expect(
      talktofitThumbAssetPath(direct),
      'assets/exercises/thumbs/barbell-bench-press.webp',
    );

    final legacy = ExerciseTemplate(
      id: 'exercise-dataset:0025',
      name: 'barbell bench press',
      createdAt: now,
      updatedAt: now,
    );
    const aliases = <String, LegacyExerciseAlias>{
      'exercise-dataset:0025': LegacyExerciseAlias(
        legacyId: 'exercise-dataset:0025',
        name: 'barbell bench press',
        nameZh: '杠铃平板卧推',
        talktofitId: 'barbell-bench-press',
        targetMuscles: <String>['pectorals'],
      ),
    };
    expect(
      talktofitThumbAssetPath(legacy, legacyAliases: aliases),
      'assets/exercises/thumbs/barbell-bench-press.webp',
    );

    final custom = ExerciseTemplate(
      id: 'custom-1',
      name: 'Custom Move',
      createdAt: now,
      updatedAt: now,
    );
    expect(talktofitThumbAssetPath(custom), isNull);
  });

  testWidgets(
    'ExerciseMediaStage and ActiveWorkoutPage left rail use 3D keyframe WebP asset',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime.utc(2026, 12, 20);
      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals', 'triceps'],
        mediaGifPath: 'talktofit:barbell-bench-press',
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Column(
                children: [
                  ExerciseMediaStage(exercise: bench, animate: false, size: 72),
                  Expanded(
                    child: ActiveWorkoutPage(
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
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final imageWidgets = tester.widgetList<Image>(find.byType(Image));
      final thumbImages = imageWidgets.where((img) {
        final rawProvider = img.image;
        final provider = rawProvider is ResizeImage
            ? rawProvider.imageProvider
            : rawProvider;
        return provider is AssetImage &&
            provider.assetName ==
                'assets/exercises/thumbs/barbell-bench-press.webp';
      }).toList();

      // Both ExerciseMediaStage card and ActiveWorkoutPage left-rail icon use
      // the pre-rendered 3D keyframe WebP screenshot.
      expect(thumbImages.length, greaterThanOrEqualTo(2));
    },
  );

  testWidgets(
    'Calendar empty day drawer supports backfilling a past-day workout',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final now = DateTime.now();
      final targetDayNum = now.day == 1 ? 2 : 1;
      final expectedDate = DateTime(now.year, now.month, targetDayNum);
      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        mediaGifPath: 'talktofit:barbell-bench-press',
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      );
      await repositories.exerciseTemplates.save(bench);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: HistoryCalendarSection()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap an empty day cell in the current month calendar.
      await tester.tap(find.text('$targetDayNum').first);
      await tester.pumpAndSettle();

      expect(find.text('当天暂无训练记录'), findsOneWidget);
      expect(find.byKey(const Key('day-sheet-backfill-button')), findsOneWidget);

      // Launch backfill setup flow.
      await tester.tap(find.byKey(const Key('day-sheet-backfill-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('补记 ${expectedDate.month}月${expectedDate.day}日 训练'),
        findsOneWidget,
      );

      // Search and pick the bench press exercise, then enter backfill editor.
      await tester.enterText(find.byType(TextField).first, '卧推');
      await tester.pumpAndSettle();
      await tester.tap(find.text('杠铃卧推').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('进入补记 (1 个动作)'));
      await tester.pumpAndSettle();

      expect(find.text('补记训练 · 不触发计时'), findsOneWidget);
      expect(find.text('保存补记'), findsOneWidget);

      await tester.tap(find.text('保存补记'));
      await tester.pumpAndSettle();

      final savedSessions = await repositories.workoutSessions.list();
      expect(savedSessions, hasLength(1));
      final saved = savedSessions.first;
      expect(saved.isCompleted, isTrue);
      expect(saved.sets, isNotEmpty);
      expect(saved.sets.every((s) => s.completed), isTrue);
      final savedLocal = saved.startedAt.toLocal();
      expect(savedLocal.year, expectedDate.year);
      expect(savedLocal.month, expectedDate.month);
      expect(savedLocal.day, expectedDate.day);
    },
  );

  test(
    'computeSessionMuscleScores handles weighted and bodyweight sessions',
    () {
      final now = DateTime.utc(2026, 12, 20);
      final bench = ExerciseTemplate(
        id: 'bench',
        name: 'barbell bench press',
        targetMuscleIds: const ['pectorals', 'triceps'],
        createdAt: now,
        updatedAt: now,
      );
      final pushup = ExerciseTemplate(
        id: 'pushup',
        name: 'push up',
        targetMuscleIds: const ['pectorals'],
        createdAt: now,
        updatedAt: now,
      );

      final weightedSession = WorkoutSession(
        id: 's-weighted',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 40)),
        status: 'completed',
        sets: const [
          ExerciseSet(
            id: '1',
            exerciseId: 'bench',
            setIndex: 0,
            reps: 10,
            weight: 80,
            completed: true,
          ),
        ],
      );
      final weightedScores = computeSessionMuscleScores(
        session: weightedSession,
        exercisesById: {'bench': bench},
      );
      expect(weightedScores['pectorals'], 1.0);
      expect(weightedScores['triceps'], greaterThan(0.0));
      expect(weightedScores['triceps'], lessThan(1.0));

      final bwSession = WorkoutSession(
        id: 's-bw',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 20)),
        status: 'completed',
        sets: const [
          ExerciseSet(
            id: '2',
            exerciseId: 'pushup',
            setIndex: 0,
            reps: 15,
            weight: 0,
            completed: true,
          ),
        ],
      );
      final bwScores = computeSessionMuscleScores(
        session: bwSession,
        exercisesById: {'pushup': pushup},
      );
      expect(bwScores['pectorals'], 1.0);
    },
  );

  testWidgets(
    'Completed session drawer renders share button, captures long poster with heatmap, saves to gallery, and shows 保存成功',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repositories = FitnessRepositories.inMemory();
      final exportService = _RecordingGalleryExportService();
      final now = DateTime.now();
      final sessionStart = DateTime(now.year, now.month, now.day, 10, 30);

      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals', 'triceps'],
        mediaGifPath: 'talktofit:barbell-bench-press',
        createdAt: sessionStart.toUtc(),
        updatedAt: sessionStart.toUtc(),
      );
      final session = WorkoutSession(
        id: 'session-share-1',
        startedAt: sessionStart.toUtc(),
        endedAt: sessionStart.add(const Duration(minutes: 45)).toUtc(),
        status: 'completed',
        exerciseOrder: const ['talktofit:barbell-bench-press'],
        sleepQuality: 4,
        energyLevel: 5,
        notes: '状态很好',
        sets: const [
          ExerciseSet(
            id: 'set-1',
            exerciseId: 'talktofit:barbell-bench-press',
            setIndex: 0,
            reps: 10,
            weight: 80,
            completed: true,
          ),
          ExerciseSet(
            id: 'set-2',
            exerciseId: 'talktofit:barbell-bench-press',
            setIndex: 1,
            reps: 8,
            weight: 85,
            completed: true,
          ),
        ],
      );
      await repositories.exerciseTemplates.save(bench);
      await repositories.workoutSessions.save(session);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fitnessRepositoriesProvider.overrideWithValue(repositories),
            exerciseDatasetProvider.overrideWith((ref) async => [bench]),
            platformExportServiceProvider.overrideWithValue(exportService),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const Scaffold(body: HistoryCalendarSection()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open the completed session drawer by tapping the date in the calendar.
      await tester.tap(find.text('${now.day}').first);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('day-session-share-button')),
        findsOneWidget,
      );

      // Render poster + encode PNG inside runAsync so Flutter engine rasterizes
      // the offscreen RepaintBoundary and finishes real async PNG encoding.
      await tester.tap(find.byKey(const Key('day-session-share-button')));
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          await Future<void>.delayed(const Duration(milliseconds: 25));
          if (exportService.callCount > 0) break;
        }
      });
      await tester.pump(const Duration(milliseconds: 100));

      expect(exportService.callCount, 1);
      expect(exportService.lastFileName, startsWith('ironlog-workout-'));
      expect(exportService.lastFileName, endsWith('.png'));
      expect(exportService.lastBytes, isNotNull);
      expect(exportService.lastBytes!.length, greaterThan(100));
      // PNG magic bytes: 0x89 'P' 'N' 'G'
      expect(exportService.lastBytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);

      // Toast shows 保存成功 above the sheet.
      expect(find.text('保存成功'), findsOneWidget);

      // Let the floating toast animation finish cleanly.
      await tester.pumpAndSettle(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'WorkoutSharePoster uses the exact same ResizeImage key as ExerciseMediaStage.thumbnailImageProvider',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.utc(2027, 1, 1, 10);
      final bench = ExerciseTemplate(
        id: 'talktofit:barbell-bench-press',
        name: 'barbell bench press',
        bodyPart: 'chest',
        equipment: 'barbell',
        targetMuscleIds: const ['pectorals'],
        mediaGifPath: 'talktofit:barbell-bench-press',
        createdAt: now,
        updatedAt: now,
      );
      final session = WorkoutSession(
        id: 'poster-key-test',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 30)),
        status: 'completed',
        exerciseOrder: const ['talktofit:barbell-bench-press'],
        sets: const [
          ExerciseSet(
            id: 's1',
            exerciseId: 'talktofit:barbell-bench-press',
            setIndex: 0,
            reps: 5,
            weight: 95,
            completed: true,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: WorkoutSharePoster(
                  session: session,
                  exercisesById: {bench.id: bench},
                  weightUnit: WeightUnit.kg,
                  bodyArtSex: 'male',
                  heatmapTone: 'ember',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final expectedProvider = ExerciseMediaStage.thumbnailImageProvider(
        'assets/exercises/thumbs/barbell-bench-press.webp',
        size: WorkoutSharePoster.exerciseIconSize,
        devicePixelRatio: 3.0,
      );
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images.any((img) => img.image == expectedProvider), isTrue);
    },
  );
}
