import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/body_metric.dart';
import '../models/exercise_template.dart';
import '../models/workout_routine_template.dart';
import '../models/workout_session.dart';
import '../storage/repositories.dart';

/// The app starts with an offline in-memory repository. The composition root
/// can override this provider with `FitnessRepositories.openHive(...)` after
/// the platform storage path is available; widgets do not know which backend
/// is active.
final fitnessRepositoriesProvider = Provider<FitnessRepositories>(
  (ref) => FitnessRepositories.inMemory(),
);

final exerciseTemplatesRepositoryProvider =
    Provider<CrudRepository<ExerciseTemplate>>(
      (ref) => ref.watch(fitnessRepositoriesProvider).exerciseTemplates,
    );

final workoutSessionsRepositoryProvider =
    Provider<CrudRepository<WorkoutSession>>(
      (ref) => ref.watch(fitnessRepositoriesProvider).workoutSessions,
    );

final workoutRoutineTemplatesRepositoryProvider =
    Provider<CrudRepository<WorkoutRoutineTemplate>>(
      (ref) => ref.watch(fitnessRepositoriesProvider).workoutRoutineTemplates,
    );

final bodyMetricsRepositoryProvider = Provider<CrudRepository<BodyMetric>>(
  (ref) => ref.watch(fitnessRepositoriesProvider).bodyMetrics,
);

List<T> _upsertInMemory<T>(
  List<T> current,
  T item,
  String Function(T) idOf,
) {
  final targetId = idOf(item);
  final index = current.indexWhere((e) => idOf(e) == targetId);
  if (index < 0) {
    return List<T>.unmodifiable(<T>[...current, item]);
  }
  final next = List<T>.of(current);
  next[index] = item;
  return List<T>.unmodifiable(next);
}

List<T> _removeInMemory<T>(
  List<T> current,
  String id,
  String Function(T) idOf,
) => List<T>.unmodifiable(current.where((e) => idOf(e) != id));

final exerciseTemplatesProvider =
    AsyncNotifierProvider<ExerciseTemplatesNotifier, List<ExerciseTemplate>>(
      ExerciseTemplatesNotifier.new,
    );

class ExerciseTemplatesNotifier extends AsyncNotifier<List<ExerciseTemplate>> {
  late CrudRepository<ExerciseTemplate> _repository;

  @override
  Future<List<ExerciseTemplate>> build() async {
    _repository = ref.watch(exerciseTemplatesRepositoryProvider);
    return List<ExerciseTemplate>.unmodifiable(await _repository.list());
  }

  Future<void> save(ExerciseTemplate template) async {
    state = await AsyncValue.guard(() async {
      await _repository.save(template);
      final current = state.valueOrNull;
      if (current == null) {
        return List<ExerciseTemplate>.unmodifiable(await _repository.list());
      }
      return _upsertInMemory(current, template, (e) => e.id);
    });
  }

  Future<void> delete(String id) async {
    state = await AsyncValue.guard(() async {
      await _repository.delete(id);
      final current = state.valueOrNull;
      if (current == null) {
        return List<ExerciseTemplate>.unmodifiable(await _repository.list());
      }
      return _removeInMemory(current, id, (e) => e.id);
    });
  }

  Future<void> replaceAll(Iterable<ExerciseTemplate> templates) async {
    final snapshot = List<ExerciseTemplate>.unmodifiable(templates);
    state = await AsyncValue.guard(() async {
      await _repository.replaceAll(snapshot);
      return snapshot;
    });
  }
}

final workoutSessionsProvider =
    AsyncNotifierProvider<WorkoutSessionsNotifier, List<WorkoutSession>>(
      WorkoutSessionsNotifier.new,
    );

class WorkoutSessionsNotifier extends AsyncNotifier<List<WorkoutSession>> {
  late CrudRepository<WorkoutSession> _repository;

  @override
  Future<List<WorkoutSession>> build() async {
    _repository = ref.watch(workoutSessionsRepositoryProvider);
    return List<WorkoutSession>.unmodifiable(await _repository.list());
  }

  Future<void> save(WorkoutSession session) async {
    state = await AsyncValue.guard(() async {
      await _repository.save(session);
      final current = state.valueOrNull;
      if (current == null) {
        return List<WorkoutSession>.unmodifiable(await _repository.list());
      }
      return _upsertInMemory(current, session, (e) => e.id);
    });
  }

  Future<void> delete(String id) async {
    state = await AsyncValue.guard(() async {
      await _repository.delete(id);
      final current = state.valueOrNull;
      if (current == null) {
        return List<WorkoutSession>.unmodifiable(await _repository.list());
      }
      return _removeInMemory(current, id, (e) => e.id);
    });
  }

  Future<void> replaceAll(Iterable<WorkoutSession> sessions) async {
    final snapshot = List<WorkoutSession>.unmodifiable(sessions);
    state = await AsyncValue.guard(() async {
      await _repository.replaceAll(snapshot);
      return snapshot;
    });
  }
}

final workoutRoutineTemplatesProvider =
    AsyncNotifierProvider<
      WorkoutRoutineTemplatesNotifier,
      List<WorkoutRoutineTemplate>
    >(WorkoutRoutineTemplatesNotifier.new);

class WorkoutRoutineTemplatesNotifier
    extends AsyncNotifier<List<WorkoutRoutineTemplate>> {
  late CrudRepository<WorkoutRoutineTemplate> _repository;

  @override
  Future<List<WorkoutRoutineTemplate>> build() async {
    _repository = ref.watch(workoutRoutineTemplatesRepositoryProvider);
    return List<WorkoutRoutineTemplate>.unmodifiable(await _repository.list());
  }

  Future<void> save(WorkoutRoutineTemplate routine) async {
    state = await AsyncValue.guard(() async {
      await _repository.save(routine);
      final current = state.valueOrNull;
      if (current == null) {
        return List<WorkoutRoutineTemplate>.unmodifiable(
          await _repository.list(),
        );
      }
      return _upsertInMemory(current, routine, (e) => e.id);
    });
  }

  Future<void> delete(String id) async {
    state = await AsyncValue.guard(() async {
      await _repository.delete(id);
      final current = state.valueOrNull;
      if (current == null) {
        return List<WorkoutRoutineTemplate>.unmodifiable(
          await _repository.list(),
        );
      }
      return _removeInMemory(current, id, (e) => e.id);
    });
  }

  Future<void> replaceAll(Iterable<WorkoutRoutineTemplate> routines) async {
    final snapshot = List<WorkoutRoutineTemplate>.unmodifiable(routines);
    state = await AsyncValue.guard(() async {
      await _repository.replaceAll(snapshot);
      return snapshot;
    });
  }
}

final bodyMetricsProvider =
    AsyncNotifierProvider<BodyMetricsNotifier, List<BodyMetric>>(
      BodyMetricsNotifier.new,
    );

class BodyMetricsNotifier extends AsyncNotifier<List<BodyMetric>> {
  late CrudRepository<BodyMetric> _repository;

  @override
  Future<List<BodyMetric>> build() async {
    _repository = ref.watch(bodyMetricsRepositoryProvider);
    return List<BodyMetric>.unmodifiable(await _repository.list());
  }

  Future<void> save(BodyMetric metric) async {
    state = await AsyncValue.guard(() async {
      await _repository.save(metric);
      final current = state.valueOrNull;
      if (current == null) {
        return List<BodyMetric>.unmodifiable(await _repository.list());
      }
      return _upsertInMemory(current, metric, (e) => e.id);
    });
  }

  Future<void> delete(String id) async {
    state = await AsyncValue.guard(() async {
      await _repository.delete(id);
      final current = state.valueOrNull;
      if (current == null) {
        return List<BodyMetric>.unmodifiable(await _repository.list());
      }
      return _removeInMemory(current, id, (e) => e.id);
    });
  }

  Future<void> replaceAll(Iterable<BodyMetric> metrics) async {
    final snapshot = List<BodyMetric>.unmodifiable(metrics);
    state = await AsyncValue.guard(() async {
      await _repository.replaceAll(snapshot);
      return snapshot;
    });
  }
}
