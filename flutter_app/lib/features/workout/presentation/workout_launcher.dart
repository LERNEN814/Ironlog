// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_routine_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/ui/motion/spring_page_route.dart';
import '../../analytics/domain/workout_history_filter.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import 'active_workout_page.dart';
import 'workout_setup_page.dart';

/// Loads and deduplicates the merged dataset + saved user exercise templates.
Future<({List<ExerciseTemplate> all, List<ExerciseTemplate> library})>
loadWorkoutExerciseCatalog(WidgetRef ref) async {
  List<ExerciseTemplate> dataset;
  try {
    dataset = await ref.read(exerciseDatasetProvider.future);
  } on Object {
    dataset =
        ref.read(exerciseDatasetProvider).valueOrNull ??
        const <ExerciseTemplate>[];
  }

  List<ExerciseTemplate> saved;
  try {
    saved = await ref.read(exerciseTemplatesRepositoryProvider).list();
  } on Object {
    saved =
        ref.read(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
  }

  final browsable = mergeBrowsableExercises(dataset: dataset, saved: saved);
  final library = canonicalizeLibraryExercises(
    dataset: dataset,
    saved: saved,
  );

  return (
    all: uniqueExerciseTemplatesById(browsable),
    library: uniqueExerciseTemplatesById(library),
  );
}

/// Saves any missing [ExerciseTemplate] snapshots into local template storage.
Future<void> persistWorkoutExerciseSnapshots(
  WidgetRef ref,
  Iterable<WorkoutRoutineExercise> exercises,
) async {
  final repository = ref.read(exerciseTemplatesRepositoryProvider);
  final existing = {
    for (final exercise in await repository.list()) exercise.id,
  };
  var changed = false;
  for (final exercise in exercises) {
    final snapshot = exercise.exerciseSnapshot;
    if (existing.add(snapshot.id)) {
      await repository.save(snapshot);
      changed = true;
    }
  }
  if (changed) {
    ref.invalidate(exerciseTemplatesProvider);
  }
}

/// Builds ordered [WorkoutRoutineExercise] entries for an existing [session],
/// synthesizing fallback snapshots for orphaned exercise IDs so sets are kept.
List<WorkoutRoutineExercise> resolveSessionRoutineExercises(
  WorkoutSession session,
  Map<String, ExerciseTemplate> byId,
) {
  final orderedIds = <String>[
    ...session.exerciseOrder,
    ...session.sets.map((set) => set.exerciseId),
  ];
  final uniqueIds = <String>[];
  for (final id in orderedIds) {
    final trimmed = id.trim();
    if (trimmed.isNotEmpty && !uniqueIds.contains(trimmed)) {
      uniqueIds.add(trimmed);
    }
  }

  final result = <WorkoutRoutineExercise>[];
  for (final id in uniqueIds) {
    final template =
        byId[id] ??
        ExerciseTemplate(
          id: id,
          name: id,
          createdAt: session.startedAt,
          updatedAt: session.startedAt,
        );
    final sets = session.sets.where((set) => set.exerciseId == id).toList()
      ..sort((a, b) => a.setIndex.compareTo(b.setIndex));
    result.add(
      WorkoutRoutineExercise(
        exerciseSnapshot: template,
        defaultSets: sets.isEmpty ? template.defaultSets : sets.length,
        defaultReps: sets.isEmpty ? template.defaultReps : sets.last.reps,
        defaultWeight: sets.isEmpty ? 0 : sets.last.weight,
      ),
    );
  }
  return result;
}

/// Opens [WorkoutSetupPage] to pick exercises and immediately launches
/// [ActiveWorkoutPage] upon confirmation.
Future<void> launchFreeWorkoutFlow(BuildContext context, WidgetRef ref) async {
  final catalog = await loadWorkoutExerciseCatalog(ref);
  if (!context.mounted) return;
  final selected = await Navigator.of(context)
      .push<List<WorkoutRoutineExercise>>(
        SpringPageRoute<List<WorkoutRoutineExercise>>(
          builder: (_) => WorkoutSetupPage(
            availableExercises: catalog.all,
            libraryExercises: catalog.library,
            onRemoveLibraryExercise: (exercise) => ref
                .read(exerciseTemplatesProvider.notifier)
                .delete(exercise.id),
          ),
        ),
      );
  if (selected == null || selected.isEmpty || !context.mounted) return;
  await persistWorkoutExerciseSnapshots(ref, selected);
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    SpringPageRoute<void>(
      builder: (_) => ActiveWorkoutPage(exercises: selected),
    ),
  );
}

/// Resumes a paused [session] inside [ActiveWorkoutPage], preserving its ID.
Future<void> resumePausedWorkoutFlow(
  BuildContext context,
  WidgetRef ref,
  WorkoutSession session,
) async {
  final catalog = await loadWorkoutExerciseCatalog(ref);
  if (!context.mounted) return;
  final byId = buildExerciseLookup(
    datasetTemplates: catalog.all,
    savedTemplates: catalog.library,
  );
  final exercises = resolveSessionRoutineExercises(session, byId);
  if (exercises.isEmpty) return;
  await Navigator.of(context).push<void>(
    SpringPageRoute<void>(
      builder: (_) => ActiveWorkoutPage(
        exercises: exercises,
        routineId: session.templateId,
        existingSession: session,
      ),
    ),
  );
}

/// Opens a historical [session] inside [ActiveWorkoutPage] in `editOnly` mode
/// (suppressing rest timers and auto-advance).
Future<void> editWorkoutSessionFlow(
  BuildContext context,
  WidgetRef ref,
  WorkoutSession session,
) async {
  final catalog = await loadWorkoutExerciseCatalog(ref);
  if (!context.mounted) return;
  final byId = buildExerciseLookup(
    datasetTemplates: catalog.all,
    savedTemplates: catalog.library,
  );
  final exercises = resolveSessionRoutineExercises(session, byId);
  if (exercises.isEmpty) return;
  await Navigator.of(context).push<void>(
    SpringPageRoute<void>(
      builder: (_) => ActiveWorkoutPage(
        exercises: exercises,
        routineId: session.templateId,
        existingSession: session,
        sessionTitle: '修改训练记录',
        editOnly: true,
      ),
    ),
  );
}

/// Opens [WorkoutSetupPage] to pick exercises and launches [ActiveWorkoutPage]
/// in backfill mode anchored to [day] (no live rest timers).
Future<void> backfillWorkoutForDateFlow(
  BuildContext context,
  WidgetRef ref,
  DateTime day,
) async {
  final catalog = await loadWorkoutExerciseCatalog(ref);
  if (!context.mounted) return;
  final dateLabel = '${day.month}月${day.day}日';
  final selected = await Navigator.of(context)
      .push<List<WorkoutRoutineExercise>>(
        SpringPageRoute<List<WorkoutRoutineExercise>>(
          builder: (_) => WorkoutSetupPage(
            availableExercises: catalog.all,
            libraryExercises: catalog.library,
            title: '补记 $dateLabel 训练',
            confirmLabelBuilder: (count) => '进入补记 ($count 个动作)',
            onRemoveLibraryExercise: (exercise) => ref
                .read(exerciseTemplatesProvider.notifier)
                .delete(exercise.id),
          ),
        ),
      );
  if (selected == null || selected.isEmpty || !context.mounted) return;
  await persistWorkoutExerciseSnapshots(ref, selected);
  if (!context.mounted) return;
  final now = DateTime.now();
  final isToday =
      day.year == now.year && day.month == now.month && day.day == now.day;
  final DateTime anchorLocal;
  if (isToday) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final candidate = now.subtract(const Duration(minutes: 45));
    anchorLocal = candidate.isBefore(dayStart) ? dayStart : candidate;
  } else {
    anchorLocal = DateTime(day.year, day.month, day.day, 18, 0);
  }
  await Navigator.of(context).push<void>(
    SpringPageRoute<void>(
      builder: (_) => ActiveWorkoutPage(
        exercises: selected,
        sessionTitle: '补记 $dateLabel',
        editOnly: true,
        initialStartedAt: anchorLocal,
      ),
    ),
  );
}

/// Starts a workout from a split [routine] inside [ActiveWorkoutPage].
Future<void> launchRoutineWorkoutFlow(
  BuildContext context,
  WidgetRef ref,
  WorkoutRoutineTemplate routine,
) async {
  var exercises = routine.exercises;
  if (exercises.isEmpty) {
    final catalog = await loadWorkoutExerciseCatalog(ref);
    if (!context.mounted) return;
    final picked = await Navigator.of(context)
        .push<List<WorkoutRoutineExercise>>(
          SpringPageRoute<List<WorkoutRoutineExercise>>(
            builder: (_) => WorkoutSetupPage(
              availableExercises: catalog.all,
              libraryExercises: catalog.library,
              title: '${routine.name} · 添加动作',
            ),
          ),
        );
    if (picked == null || picked.isEmpty || !context.mounted) return;
    exercises = picked;
    await ref
        .read(workoutRoutineTemplatesProvider.notifier)
        .save(
          routine.copyWith(
            exercises: exercises,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
  }

  await persistWorkoutExerciseSnapshots(ref, exercises);
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    SpringPageRoute<void>(
      builder: (_) => ActiveWorkoutPage(
        exercises: exercises,
        routineId: routine.id,
        sessionTitle: routine.name,
      ),
    ),
  );
}
