import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_set.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_routine_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/glass/glass_sheet.dart';
import '../../../core/ui/motion/rest_glow.dart';
import '../../analytics/domain/personal_records.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_detail_sheet.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../exercises/presentation/exercise_media_stage.dart';
import '../application/exercise_ranking.dart';
import '../application/rest_timer_controller.dart';
import '../application/weight_utils.dart';
import 'widgets/exercise_swap_sheet.dart';
import 'widgets/post_workout_checkin_sheet.dart';
import 'widgets/rest_timer_capsule.dart';
import 'widgets/set_row_card.dart';

/// Full-featured gym-floor workout logging screen with magnetic drag-reorder
/// sidebar, trash drop target, `GIF 演示`, per-exercise rest settings,
/// completed-set-preserving exercise swap, `SetRowCard`, floating
/// `RestTimerCapsule`, and `PostWorkoutCheckinSheet`.
class ActiveWorkoutPage extends ConsumerStatefulWidget {
  const ActiveWorkoutPage({
    super.key,
    required this.exercises,
    this.routineId,
    this.existingSession,
    this.sessionTitle,
  });

  final List<WorkoutRoutineExercise> exercises;
  final String? routineId;
  final WorkoutSession? existingSession;
  final String? sessionTitle;

  @override
  ConsumerState<ActiveWorkoutPage> createState() => _ActiveWorkoutPageState();
}

class _ActiveWorkoutPageState extends ConsumerState<ActiveWorkoutPage> {
  static const Uuid _uuid = Uuid();

  final GlobalKey<RestGlowState> _restGlowKey = GlobalKey<RestGlowState>();
  late final PageController _pageController;
  late List<WorkoutRoutineExercise> _exercises;
  late List<List<ExerciseSet>> _sets;
  late String _sessionId;
  late DateTime _startedAt;
  DateTime? _endedAt;
  late String _status;
  String? _notes;
  int? _sleepQuality;
  int? _energyLevel;
  var _current = 0;
  var _isDragging = false;
  var _isPausing = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingSession;
    final initialUnit =
        ref.read(appSettingsProvider).valueOrNull?.weightUnit ?? WeightUnit.kg;

    _sessionId =
        existing?.id ?? 'active-${DateTime.now().microsecondsSinceEpoch}';
    _startedAt = existing?.startedAt ?? DateTime.now().toUtc();
    _endedAt = existing?.endedAt;
    _status = existing?.status == 'completed' ? 'completed' : 'active';
    _notes = existing?.notes;
    _sleepQuality = existing?.sleepQuality;
    _energyLevel = existing?.energyLevel;
    _exercises = _orderExercises(widget.exercises, existing?.exerciseOrder);
    _sets = _restoreSets(_exercises, existing, initialUnit);
    final firstOpenSet = _sets.indexWhere(
      (sets) => sets.any((set) => !set.completed),
    );
    _current = firstOpenSet < 0 ? 0 : firstOpenSet;
    _pageController = PageController(initialPage: _current);
  }

  List<WorkoutRoutineExercise> _orderExercises(
    List<WorkoutRoutineExercise> source,
    List<String>? order,
  ) {
    if (order == null || order.isEmpty) return List.of(source);
    final byId = <String, WorkoutRoutineExercise>{
      for (final exercise in source) exercise.exerciseSnapshot.id: exercise,
    };
    final ordered = <WorkoutRoutineExercise>[];
    for (final id in order) {
      final exercise = byId.remove(id);
      if (exercise != null) ordered.add(exercise);
    }
    ordered.addAll(byId.values);
    return ordered;
  }

  List<List<ExerciseSet>> _restoreSets(
    List<WorkoutRoutineExercise> exercises,
    WorkoutSession? existing,
    WeightUnit defaultUnit,
  ) {
    final savedByExercise = <String, List<ExerciseSet>>{};
    if (existing != null) {
      for (final set in existing.sets) {
        savedByExercise.putIfAbsent(set.exerciseId, () => []).add(set);
      }
    }
    return [
      for (final exercise in exercises)
        savedByExercise[exercise.exerciseSnapshot.id] != null &&
                savedByExercise[exercise.exerciseSnapshot.id]!.isNotEmpty
            ? (List<ExerciseSet>.of(
                savedByExercise[exercise.exerciseSnapshot.id]!,
              )..sort((a, b) => a.setIndex.compareTo(b.setIndex)))
            : [
                for (var index = 0; index < exercise.defaultSets; index++)
                  ExerciseSet(
                    id: _uuid.v4(),
                    exerciseId: exercise.exerciseSnapshot.id,
                    setIndex: index,
                    reps: exercise.defaultReps,
                    weight: exercise.defaultWeight,
                    unit: defaultUnit,
                  ),
              ],
    ];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool _isExerciseComplete(int index) =>
      _sets[index].isNotEmpty && _sets[index].every((set) => set.completed);

  void _goTo(int index) {
    if (index < 0 ||
        index >= _exercises.length ||
        !_pageController.hasClients) {
      return;
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  List<WorkoutSession> _priorCompletedSessions(List<WorkoutSession> all) => all
      .where((session) => session.id != _sessionId && session.isCompleted)
      .toList(growable: false);

  List<ExerciseSet> _lastCompletedSetsFor(
    String exerciseId,
    List<WorkoutSession> priorCompleted,
  ) {
    final sorted = [...priorCompleted]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    for (final session in sorted) {
      final matching =
          session.sets
              .where(
                (set) =>
                    set.exerciseId == exerciseId &&
                    set.completed &&
                    set.reps > 0,
              )
              .toList()
            ..sort((a, b) => a.setIndex.compareTo(b.setIndex));
      if (matching.isNotEmpty) return matching;
    }
    return const <ExerciseSet>[];
  }

  void _toggleSet(
    int exerciseIndex,
    int setIndex,
    bool value, {
    required AppSettings settings,
    required Map<String, double> priorWeightPrs,
  }) {
    final template = _exercises[exerciseIndex].exerciseSnapshot;
    final currentSet = _sets[exerciseIndex][setIndex];
    final isNewPr =
        value &&
        currentSet.setType != SetType.warmup &&
        currentSet.weight > 0 &&
        currentSet.weight > (priorWeightPrs[template.id] ?? 0);

    if (value) {
      if (isNewPr) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.mediumImpact();
      }
    } else {
      HapticFeedback.selectionClick();
    }

    setState(() {
      _sets[exerciseIndex][setIndex] = currentSet.copyWith(completed: value);
    });
    unawaited(_persist());

    if (value && currentSet.setType != SetType.warmup) {
      final restSeconds =
          settings.exerciseRestSeconds[template.id] ??
          settings.defaultRestSeconds;
      unawaited(
        ref
            .read(restTimerProvider.notifier)
            .start(
              restSeconds,
              exerciseId: template.id,
              alertMode: settings.restAlertMode,
              vibrate: settings.restVibrationEnabled,
            ),
      );
    }

    if (value &&
        _isExerciseComplete(exerciseIndex) &&
        exerciseIndex < _sets.length - 1) {
      Future<void>.delayed(const Duration(milliseconds: 260), () {
        if (mounted) _goTo(exerciseIndex + 1);
      });
    }
  }

  void _updateSet(int exerciseIndex, int setIndex, ExerciseSet updated) {
    setState(() {
      _sets[exerciseIndex][setIndex] = updated;
    });
    unawaited(_persist());
  }

  void _addSet(int exerciseIndex, WeightUnit weightUnit) {
    HapticFeedback.selectionClick();
    setState(() {
      final sets = _sets[exerciseIndex];
      final template = _exercises[exerciseIndex].exerciseSnapshot;
      final reference = sets.isNotEmpty ? sets.last : null;
      sets.add(
        ExerciseSet(
          id: _uuid.v4(),
          exerciseId: template.id,
          setIndex: sets.length,
          reps: reference?.reps ?? _exercises[exerciseIndex].defaultReps,
          weight: reference?.weight ?? _exercises[exerciseIndex].defaultWeight,
          unit: weightUnit,
          setType: reference?.setType == SetType.warmup
              ? SetType.working
              : (reference?.setType ?? SetType.working),
        ),
      );
    });
    unawaited(_persist());
  }

  void _removeSet(int exerciseIndex, int setIndex) {
    if (_sets[exerciseIndex].length <= 1) return;
    HapticFeedback.selectionClick();
    setState(() {
      final sets = _sets[exerciseIndex];
      sets.removeAt(setIndex);
      for (var i = 0; i < sets.length; i++) {
        sets[i] = sets[i].copyWith(setIndex: i);
      }
    });
    unawaited(_persist());
  }

  void _prefillFromHistory(
    int exerciseIndex,
    List<ExerciseSet> historySets,
    WeightUnit weightUnit,
  ) {
    if (historySets.isEmpty) return;
    HapticFeedback.selectionClick();
    final top = historySets.reduce(
      (best, candidate) => candidate.weight > best.weight ? candidate : best,
    );
    setState(() {
      final targetSets = _sets[exerciseIndex];
      for (var i = 0; i < targetSets.length; i++) {
        if (targetSets[i].completed) continue;
        final source = i < historySets.length ? historySets[i] : top;
        targetSets[i] = targetSets[i].copyWith(
          weight: source.weight,
          reps: source.reps,
          unit: weightUnit,
        );
      }
    });
    unawaited(_persist());
  }

  Future<void> _persist({
    String? status,
    int? sleepQuality,
    int? energyLevel,
    String? notes,
  }) async {
    final saved = await _buildAndPersistSession(
      status: status,
      sleepQuality: sleepQuality,
      energyLevel: energyLevel,
      notes: notes,
    );
    if (!mounted) return;
    _endedAt = saved.endedAt;
    _notes = saved.notes;
    _sleepQuality = saved.sleepQuality;
    _energyLevel = saved.energyLevel;
  }

  Future<WorkoutSession> _buildAndPersistSession({
    String? status,
    int? sleepQuality,
    int? energyLevel,
    String? notes,
  }) async {
    final nextStatus = status ?? _status;
    _status = nextStatus;
    final endedAt = nextStatus == 'completed'
        ? (_endedAt ?? DateTime.now().toUtc())
        : null;
    final session = WorkoutSession(
      id: _sessionId,
      startedAt: _startedAt,
      endedAt: endedAt,
      status: nextStatus,
      exerciseOrder: _exercises
          .map((exercise) => exercise.exerciseSnapshot.id)
          .toList(),
      templateId: widget.routineId ?? widget.existingSession?.templateId,
      notes: notes ?? _notes,
      sleepQuality: sleepQuality ?? _sleepQuality,
      energyLevel: energyLevel ?? _energyLevel,
      schemaVersion: math.max(2, widget.existingSession?.schemaVersion ?? 2),
      sets: [for (final sets in _sets) ...sets],
    );
    await ref.read(workoutSessionsProvider.notifier).save(session);
    return session;
  }

  void _popIfPossible() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<void> _pauseWorkout() async {
    if (_isPausing) return;
    _isPausing = true;
    try {
      unawaited(ref.read(restTimerProvider.notifier).skip());
      await _persist(status: _status == 'completed' ? 'completed' : 'paused');
      if (!mounted) return;
      _popIfPossible();
    } finally {
      _isPausing = false;
    }
  }

  void _reorderExercises(String draggedId, String targetId) {
    final oldIndex = _exercises.indexWhere(
      (exercise) => exercise.exerciseSnapshot.id == draggedId,
    );
    final targetIndex = _exercises.indexWhere(
      (exercise) => exercise.exerciseSnapshot.id == targetId,
    );
    if (oldIndex < 0 || targetIndex < 0 || oldIndex == targetIndex) {
      return;
    }
    setState(() {
      final exercise = _exercises.removeAt(oldIndex);
      final sets = _sets.removeAt(oldIndex);
      _exercises.insert(targetIndex, exercise);
      _sets.insert(targetIndex, sets);
      final newIndex = targetIndex;
      if (_current == oldIndex) {
        _current = newIndex;
      } else if (oldIndex < _current && newIndex >= _current) {
        _current -= 1;
      } else if (oldIndex > _current && newIndex <= _current) {
        _current += 1;
      }
    });
    _syncPageAfterListChange();
    unawaited(_persist());
  }

  Future<void> _deleteExercise(String exerciseId) async {
    if (_exercises.length <= 1) {
      return;
    }
    final index = _exercises.indexWhere(
      (exercise) => exercise.exerciseSnapshot.id == exerciseId,
    );
    if (index < 0) return;
    setState(() {
      _exercises.removeAt(index);
      _sets.removeAt(index);
      if (_current >= _exercises.length) {
        _current = _exercises.length - 1;
      } else if (index < _current) {
        _current -= 1;
      }
    });
    _syncPageAfterListChange();
    await _persist();
  }

  void _syncPageAfterListChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      final page = _pageController.page?.round();
      if (page != _current) _pageController.jumpToPage(_current);
    });
  }

  Future<List<ExerciseTemplate>> _collectAvailableExercises() async {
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
    final byId = <String, ExerciseTemplate>{
      for (final e in dataset) e.id: e,
      for (final e in saved) e.id: e,
      for (final e in _exercises) e.exerciseSnapshot.id: e.exerciseSnapshot,
    };
    return byId.values.toList(growable: false);
  }

  Future<void> _swapExercise(int exerciseIndex) async {
    final currentTemplate = _exercises[exerciseIndex].exerciseSnapshot;
    final settings =
        ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final sessions =
        ref.read(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final available = await _collectAvailableExercises();
    if (!mounted) return;
    final activeIds = _exercises.map((e) => e.exerciseSnapshot.id).toSet();
    final candidates = available
        .where((e) => !activeIds.contains(e.id))
        .toList(growable: false);

    final replacement = await showExerciseSwapSheet(
      context: context,
      currentExercise: currentTemplate,
      availableExercises: candidates,
      excludedIds: activeIds,
      pinnedIds: settings.pinnedExerciseIds.toSet(),
      usageStats: computeExerciseUsageStats(sessions),
    );
    if (replacement == null || !mounted) return;
    if (replacement.id == currentTemplate.id) return;

    await _ensureTemplatePersisted(replacement);
    if (!mounted) return;

    final priorCompleted = _priorCompletedSessions(sessions);
    final historySets = _lastCompletedSetsFor(replacement.id, priorCompleted);
    final prefillWeight = historySets.isNotEmpty
        ? historySets.last.weight
        : 0.0;
    final prefillReps = historySets.isNotEmpty
        ? historySets.last.reps
        : replacement.defaultReps;

    final currentSets = _sets[exerciseIndex];
    final completedSets = currentSets
        .where((set) => set.completed)
        .toList(growable: true);
    final incompleteCount = currentSets.where((set) => !set.completed).length;

    if (completedSets.isEmpty) {
      // Case 1: 0 completed sets -> replace A cleanly in place.
      final targetSetCount = currentSets.isNotEmpty
          ? currentSets.length
          : replacement.defaultSets;
      setState(() {
        _exercises[exerciseIndex] = WorkoutRoutineExercise(
          exerciseSnapshot: replacement,
          defaultSets: targetSetCount,
          defaultReps: prefillReps,
          defaultWeight: prefillWeight,
        );
        _sets[exerciseIndex] = [
          for (var i = 0; i < targetSetCount; i++)
            ExerciseSet(
              id: _uuid.v4(),
              exerciseId: replacement.id,
              setIndex: i,
              reps: i < historySets.length ? historySets[i].reps : prefillReps,
              weight: i < historySets.length
                  ? historySets[i].weight
                  : prefillWeight,
              unit: settings.weightUnit,
            ),
        ];
      });
    } else {
      // Case 2: >=1 completed sets -> keep A's completed sets intact, insert B
      // right after A with uncompleted sets.
      final newSetCount = incompleteCount > 0
          ? incompleteCount
          : replacement.defaultSets;
      for (var i = 0; i < completedSets.length; i++) {
        completedSets[i] = completedSets[i].copyWith(setIndex: i);
      }

      final newExercise = WorkoutRoutineExercise(
        exerciseSnapshot: replacement,
        defaultSets: newSetCount,
        defaultReps: prefillReps,
        defaultWeight: prefillWeight,
      );
      final newSets = [
        for (var i = 0; i < newSetCount; i++)
          ExerciseSet(
            id: _uuid.v4(),
            exerciseId: replacement.id,
            setIndex: i,
            reps: i < historySets.length ? historySets[i].reps : prefillReps,
            weight: i < historySets.length
                ? historySets[i].weight
                : prefillWeight,
            unit: settings.weightUnit,
          ),
      ];

      final insertIndex = exerciseIndex + 1;
      setState(() {
        _sets[exerciseIndex] = completedSets;
        _exercises.insert(insertIndex, newExercise);
        _sets.insert(insertIndex, newSets);
        _current = insertIndex;
      });
      _syncPageAfterListChange();
    }

    await _persist();
  }

  Future<void> _addExerciseToSession() async {
    final settings =
        ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final sessions =
        ref.read(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final available = await _collectAvailableExercises();
    if (!mounted) return;
    final activeIds = _exercises.map((e) => e.exerciseSnapshot.id).toSet();
    final ranked = rankExercisesForSelection(
      exercises: available.where((e) => !activeIds.contains(e.id)),
      pinnedIds: settings.pinnedExerciseIds.toSet(),
      stats: computeExerciseUsageStats(sessions),
    );

    final picked = await showIronGlassSheet<ExerciseTemplate>(
      context: context,
      builder: (sheetContext) => _AddExerciseSheet(candidates: ranked),
    );
    if (picked == null || !mounted) return;

    await _ensureTemplatePersisted(picked);
    if (!mounted) return;

    final priorCompleted = _priorCompletedSessions(sessions);
    final historySets = _lastCompletedSetsFor(picked.id, priorCompleted);
    final prefillWeight = historySets.isNotEmpty
        ? historySets.last.weight
        : 0.0;
    final prefillReps = historySets.isNotEmpty
        ? historySets.last.reps
        : picked.defaultReps;
    final setCount = picked.defaultSets;

    setState(() {
      _exercises.add(
        WorkoutRoutineExercise(
          exerciseSnapshot: picked,
          defaultSets: setCount,
          defaultReps: prefillReps,
          defaultWeight: prefillWeight,
        ),
      );
      _sets.add([
        for (var i = 0; i < setCount; i++)
          ExerciseSet(
            id: _uuid.v4(),
            exerciseId: picked.id,
            setIndex: i,
            reps: i < historySets.length ? historySets[i].reps : prefillReps,
            weight: i < historySets.length
                ? historySets[i].weight
                : prefillWeight,
            unit: settings.weightUnit,
          ),
      ]);
      _current = _exercises.length - 1;
    });
    _syncPageAfterListChange();
    await _persist();
  }

  Future<void> _ensureTemplatePersisted(ExerciseTemplate template) async {
    final repo = ref.read(exerciseTemplatesRepositoryProvider);
    final existing = await repo.list();
    if (!existing.any((e) => e.id == template.id)) {
      await repo.save(template);
      ref.invalidate(exerciseTemplatesProvider);
    }
  }

  Future<void> _editExerciseRestDuration(
    ExerciseTemplate template,
    AppSettings settings,
  ) async {
    final currentSeconds =
        settings.exerciseRestSeconds[template.id] ??
        settings.defaultRestSeconds;
    const presets = <int>[60, 90, 120, 150, 180, 240];

    await showIronGlassSheet<void>(
      context: context,
      builder: (sheetContext) {
        var selected = currentSeconds;
        return StatefulBuilder(
          builder: (context, setModalState) {
            final colors = AppColors.of(context);
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '组间休息 · ${localizedExerciseName(template.name)}',
                    style: AppTypography.sectionTitle,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(64, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setModalState(() {
                            selected = (selected - 30).clamp(
                              AppSettings.minRestSeconds,
                              AppSettings.maxRestSeconds,
                            );
                          });
                        },
                        child: const Text('-30s'),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${selected}s',
                            style: AppTypography.tabularNumbers(
                              AppTypography.heroMetric.copyWith(
                                color: colors.accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(64, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setModalState(() {
                            selected = (selected + 30).clamp(
                              AppSettings.minRestSeconds,
                              AppSettings.maxRestSeconds,
                            );
                          });
                        },
                        child: const Text('+30s'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in presets)
                        ChoiceChip(
                          label: Text('${preset}s'),
                          selected: selected == preset,
                          selectedColor: colors.accent.withValues(alpha: 0.2),
                          onSelected: (_) =>
                              setModalState(() => selected = preset),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Flexible(
                        child: TextButton(
                          onPressed: () async {
                            await ref
                                .read(appSettingsProvider.notifier)
                                .setExerciseRestSeconds(
                                  settings,
                                  template.id,
                                  null,
                                );
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop();
                            }
                          },
                          child: Text('恢复默认 (${settings.defaultRestSeconds}s)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () async {
                          await ref
                              .read(appSettingsProvider.notifier)
                              .setExerciseRestSeconds(
                                settings,
                                template.id,
                                selected,
                              );
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                          }
                        },
                        child: const Text('保存'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _finishWorkout() async {
    final completedCount = _sets
        .expand((list) => list)
        .where((set) => set.completed)
        .length;
    if (completedCount == 0) {
      final finishEmpty = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('完成本次训练？'),
          content: const Text('当前没有已勾选完成的训练组，仍要结束并保存吗？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('继续训练'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('完成训练'),
            ),
          ],
        ),
      );
      if (finishEmpty != true || !mounted) return;
      unawaited(ref.read(restTimerProvider.notifier).skip());
      await _persist(status: 'completed');
      if (!mounted) return;
      _popIfPossible();
      return;
    }

    final settings =
        ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final allSessions =
        ref.read(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final priorCompleted = _priorCompletedSessions(allSessions);
    final namesById = <String, String>{
      for (final item in _exercises)
        item.exerciseSnapshot.id: item.exerciseSnapshot.name,
    };

    final didSave = await showPostWorkoutCheckinSheet(
      context: context,
      priorSessions: priorCompleted,
      weightUnit: settings.weightUnit,
      exerciseNamesById: namesById,
      initialSleepQuality: _sleepQuality,
      initialEnergyLevel: _energyLevel,
      initialNotes: _notes,
      onSubmit:
          ({
            int? sleepQuality,
            int? energyLevel,
            String? notes,
            String? routineName,
          }) async {
            unawaited(ref.read(restTimerProvider.notifier).skip());
            final savedSession = await _buildAndPersistSession(
              status: 'completed',
              sleepQuality: sleepQuality,
              energyLevel: energyLevel,
              notes: notes,
            );
            _endedAt = savedSession.endedAt;
            _sleepQuality = savedSession.sleepQuality;
            _energyLevel = savedSession.energyLevel;
            _notes = savedSession.notes;

            if (routineName != null && routineName.isNotEmpty) {
              await _saveSplitRoutine(routineName);
            }
            return savedSession;
          },
    );

    if (didSave && mounted) {
      _popIfPossible();
    }
  }

  Future<void> _saveSplitRoutine(String name) async {
    final now = DateTime.now().toUtc();
    final snapshots = <WorkoutRoutineExercise>[];
    for (var i = 0; i < _exercises.length; i++) {
      final source = _exercises[i];
      final sets = _sets[i];
      if (sets.isEmpty) continue;
      snapshots.add(
        WorkoutRoutineExercise(
          exerciseSnapshot: source.exerciseSnapshot,
          defaultSets: sets.length,
          defaultReps: sets.last.reps,
          defaultWeight: sets.last.weight,
        ),
      );
    }
    if (snapshots.isEmpty) return;
    await ref
        .read(workoutRoutineTemplatesProvider.notifier)
        .save(
          WorkoutRoutineTemplate(
            id: _uuid.v4(),
            name: name,
            sourceSessionId: _sessionId,
            exercises: snapshots,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    if (_exercises.isEmpty) {
      return const Scaffold(body: Center(child: Text('请先选择动作')));
    }

    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final allSessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final priorCompleted = _priorCompletedSessions(allSessions);
    final priorWeightPrs = personalRecordsByExercise(priorCompleted);
    final titleText = widget.sessionTitle?.trim().isNotEmpty == true
        ? widget.sessionTitle!
        : '正在训练';

    ref.listen<RestTimerState>(restTimerProvider, (previous, next) {
      if (previous != null && !previous.justFinished && next.justFinished) {
        _restGlowKey.currentState?.flash();
      }
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_pauseWorkout());
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Scaffold(
            appBar: AppBar(
          leading: IconButton(
            tooltip: '暂停并返回',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _pauseWorkout,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titleText),
              const Text('逐组完成，动作会自动推进', style: TextStyle(fontSize: 12)),
            ],
          ),
          actions: [
            IconButton(
              tooltip: '暂停并退出训练',
              icon: const Icon(Icons.close_rounded),
              onPressed: _pauseWorkout,
            ),
          ],
        ),
      body: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                _WorkoutSidebar(
                  exercises: _exercises,
                  sets: _sets,
                  current: _current,
                  isDragging: _isDragging,
                  onSelect: _goTo,
                  onReorder: _reorderExercises,
                  onDelete: _deleteExercise,
                  onAddExercise: _addExerciseToSession,
                  onDragStarted: () => setState(() => _isDragging = true),
                  onDragEnded: () => setState(() => _isDragging = false),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _exercises.length,
                    onPageChanged: (index) => setState(() => _current = index),
                    itemBuilder: (context, index) {
                      final template = _exercises[index].exerciseSnapshot;
                      final restSeconds =
                          settings.exerciseRestSeconds[template.id] ??
                          settings.defaultRestSeconds;
                      final lastHistory = _lastCompletedSetsFor(
                        template.id,
                        priorCompleted,
                      );
                      return _ExerciseCard(
                        key: ValueKey('${template.id}-$index'),
                        template: template,
                        sets: _sets[index],
                        weightUnit: settings.weightUnit,
                        restSeconds: restSeconds,
                        lastHistorySets: lastHistory,
                        priorWeightPrKg: priorWeightPrs[template.id] ?? 0,
                        onOpenDemo: () => showExerciseDetailSheet(
                          context: context,
                          exercise: template,
                        ),
                        onEditRest: () =>
                            _editExerciseRestDuration(template, settings),
                        onSwap: () => _swapExercise(index),
                        onPrefillLast: () => _prefillFromHistory(
                          index,
                          lastHistory,
                          settings.weightUnit,
                        ),
                        onSetChanged: (setIndex, value) => _toggleSet(
                          index,
                          setIndex,
                          value,
                          settings: settings,
                          priorWeightPrs: priorWeightPrs,
                        ),
                        onSetUpdated: (setIndex, set) =>
                            _updateSet(index, setIndex, set),
                        onAddSet: () => _addSet(index, settings.weightUnit),
                        onRemoveSet: (setIndex) => _removeSet(index, setIndex),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: RestTimerCapsule(),
          ),
          _WorkoutActionBar(onPause: _pauseWorkout, onComplete: _finishWorkout),
        ],
      ),
    ),
    RestGlow(key: _restGlowKey),
        ],
      ),
    );
  }
}

class _WorkoutSidebar extends StatefulWidget {
  const _WorkoutSidebar({
    required this.exercises,
    required this.sets,
    required this.current,
    required this.isDragging,
    required this.onSelect,
    required this.onReorder,
    required this.onDelete,
    required this.onAddExercise,
    required this.onDragStarted,
    required this.onDragEnded,
  });

  final List<WorkoutRoutineExercise> exercises;
  final List<List<ExerciseSet>> sets;
  final int current;
  final bool isDragging;
  final ValueChanged<int> onSelect;
  final void Function(String draggedId, String targetId) onReorder;
  final Future<void> Function(String exerciseId) onDelete;
  final VoidCallback onAddExercise;
  final VoidCallback onDragStarted;
  final VoidCallback onDragEnded;

  @override
  State<_WorkoutSidebar> createState() => _WorkoutSidebarState();
}

class _WorkoutSidebarState extends State<_WorkoutSidebar> {
  String? _draggedId;
  String? _hoveredTargetId;

  void _startDrag(String exerciseId) {
    _draggedId = exerciseId;
    _hoveredTargetId = null;
    widget.onDragStarted();
  }

  void _endDrag() {
    _draggedId = null;
    _hoveredTargetId = null;
    widget.onDragEnded();
  }

  bool _acceptTarget(String draggedId, String targetId) {
    if (draggedId == targetId) return false;
    // DragTarget can receive another will-accept callback after its parent
    // rebuilds. Ignore that duplicate until the pointer leaves this target;
    // otherwise a live reorder could immediately toggle back.
    if (_draggedId == draggedId && _hoveredTargetId == targetId) return true;
    _draggedId = draggedId;
    _hoveredTargetId = targetId;
    widget.onReorder(draggedId, targetId);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return Container(
      width: 88,
      decoration: BoxDecoration(
        color: colors.cardSurface.withValues(alpha: 0.7),
        border: Border(right: BorderSide(color: colors.cardBorder)),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
              itemCount: widget.exercises.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == widget.exercises.length) {
                  return InkWell(
                    key: const Key('workout-add-exercise-button'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: widget.onAddExercise,
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: colors.accent.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 20,
                            color: colors.accent,
                          ),
                          Text(
                            '加动作',
                            style: AppTypography.label.copyWith(
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final template = widget.exercises[index].exerciseSnapshot;
                final done = widget.sets[index]
                    .where((set) => set.completed)
                    .length;
                final selected = index == widget.current;
                final thumbnail = _ExerciseThumbnail(
                  template: template,
                  done: done,
                  total: widget.sets[index].length,
                  selected: selected,
                );
                return Semantics(
                  key: ValueKey('workout-action-${template.id}'),
                  button: true,
                  label:
                      '${localizedExerciseName(template.name)}，$done/${widget.sets[index].length} 组完成',
                  child: LongPressDraggable<String>(
                    data: template.id,
                    axis: Axis.vertical,
                    onDragStarted: () => _startDrag(template.id),
                    onDragEnd: (_) => _endDrag(),
                    feedback: Material(
                      color: Colors.transparent,
                      child: SizedBox(width: 68, child: thumbnail),
                    ),
                    childWhenDragging: Opacity(opacity: .35, child: thumbnail),
                    child: DragTarget<String>(
                      onWillAcceptWithDetails: (details) =>
                          _acceptTarget(details.data, template.id),
                      onLeave: (_) {
                        if (_hoveredTargetId == template.id) {
                          _hoveredTargetId = null;
                        }
                      },
                      builder: (context, candidate, rejected) => InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => widget.onSelect(index),
                        child: _ExerciseThumbnail(
                          template: template,
                          done: done,
                          total: widget.sets[index].length,
                          selected: selected,
                          highlighted: candidate.isNotEmpty,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: widget.isDragging
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
                    child: DragTarget<String>(
                      key: const ValueKey('trash-target'),
                      onWillAcceptWithDetails: (_) =>
                          widget.exercises.length > 1,
                      onAcceptWithDetails: (details) =>
                          widget.onDelete(details.data),
                      builder: (context, candidate, rejected) => Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: candidate.isNotEmpty
                                ? colorScheme.error
                                : colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            color: candidate.isNotEmpty
                                ? colorScheme.onError
                                : colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('no-trash-target')),
          ),
        ],
      ),
    );
  }
}

class _ExerciseThumbnail extends StatelessWidget {
  const _ExerciseThumbnail({
    required this.template,
    required this.done,
    required this.total,
    required this.selected,
    this.highlighted = false,
  });

  final ExerciseTemplate template;
  final int done;
  final int total;
  final bool selected;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 76,
      decoration: BoxDecoration(
        color: highlighted || selected
            ? colors.accent.withValues(alpha: 0.18)
            : colors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected || highlighted ? colors.accent : colors.cardBorder,
          width: selected || highlighted ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (template.mediaGifPath != null)
            Image.asset(
              template.mediaGifPath!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.fitness_center_rounded),
            )
          else
            const Icon(Icons.fitness_center_rounded),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: 20,
              color: Colors.black.withValues(alpha: .64),
              alignment: Alignment.center,
              child: Text(
                '$done/$total',
                style: AppTypography.tabularNumbers(
                  const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkoutActionBar extends StatelessWidget {
  const _WorkoutActionBar({required this.onPause, required this.onComplete});

  final VoidCallback onPause;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onPause,
              icon: const Icon(Icons.pause_rounded),
              label: const Text('暂停'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: onComplete,
              icon: const Icon(Icons.check_rounded),
              label: const Text('完成训练'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: colors.accent,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    super.key,
    required this.template,
    required this.sets,
    required this.weightUnit,
    required this.restSeconds,
    required this.lastHistorySets,
    required this.priorWeightPrKg,
    required this.onOpenDemo,
    required this.onEditRest,
    required this.onSwap,
    required this.onPrefillLast,
    required this.onSetChanged,
    required this.onSetUpdated,
    required this.onAddSet,
    required this.onRemoveSet,
  });

  final ExerciseTemplate template;
  final List<ExerciseSet> sets;
  final WeightUnit weightUnit;
  final int restSeconds;
  final List<ExerciseSet> lastHistorySets;
  final double priorWeightPrKg;
  final VoidCallback onOpenDemo;
  final VoidCallback onEditRest;
  final VoidCallback onSwap;
  final VoidCallback onPrefillLast;
  final void Function(int, bool) onSetChanged;
  final void Function(int, ExerciseSet) onSetUpdated;
  final VoidCallback onAddSet;
  final ValueChanged<int> onRemoveSet;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final equipmentLabel = localizedEquipment(template.equipment);
    final musclesLabel = localizedMuscleNames(template.targetMuscleIds);

    final topHistorySet = lastHistorySets.isEmpty
        ? null
        : lastHistorySets.reduce(
            (best, candidate) =>
                candidate.weight > best.weight ? candidate : best,
          );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: GlassCard(
              borderRadius: BorderRadius.circular(22),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExerciseMediaStage(
                        exercise: template,
                        animate: false,
                        size: 56,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              localizedExerciseName(template.name),
                              style: AppTypography.sectionTitle,
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                _HeaderTag(
                                  label: equipmentLabel,
                                  color: colors.accent,
                                ),
                                if (musclesLabel.isNotEmpty)
                                  Text(
                                    musclesLabel,
                                    style: AppTypography.caption.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: Icon(
                          Icons.play_circle_outline_rounded,
                          size: 16,
                          color: colors.accent,
                        ),
                        label: const Text('GIF 演示'),
                        onPressed: onOpenDemo,
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.timer_outlined,
                          size: 16,
                          color: colors.accent,
                        ),
                        label: Text('休息 ${restSeconds}s'),
                        onPressed: onEditRest,
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.swap_horiz_rounded,
                          size: 16,
                          color: colors.accent,
                        ),
                        label: const Text('替换动作'),
                        onPressed: onSwap,
                      ),
                    ],
                  ),
                  if (topHistorySet != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.canvas.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.history_rounded,
                            size: 15,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '上次：${formatWeightLabel(topHistorySet.weight, weightUnit)} × ${topHistorySet.reps}',
                              style: AppTypography.tabularNumbers(
                                AppTypography.caption.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: onPrefillLast,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            child: const Text('沿用上次'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var index = 0; index < sets.length; index++)
            SetRowCard(
              key: ValueKey(sets[index].id),
              index: index,
              set: sets[index],
              weightUnit: weightUnit,
              isPr:
                  sets[index].completed &&
                  sets[index].setType != SetType.warmup &&
                  sets[index].weight > 0 &&
                  sets[index].weight > priorWeightPrKg,
              canDelete: sets.length > 1,
              onChanged: (set) => onSetUpdated(index, set),
              onCompletedChanged: (value) => onSetChanged(index, value),
              onDelete: () => onRemoveSet(index),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: OutlinedButton.icon(
              onPressed: onAddSet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('添加一组'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderTag extends StatelessWidget {
  const _HeaderTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(label, style: AppTypography.label.copyWith(color: color)),
    );
  }
}

class _AddExerciseSheet extends StatefulWidget {
  const _AddExerciseSheet({required this.candidates});

  final List<ExerciseTemplate> candidates;

  @override
  State<_AddExerciseSheet> createState() => _AddExerciseSheetState();
}

class _AddExerciseSheetState extends State<_AddExerciseSheet> {
  final TextEditingController _query = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final q = _search.trim().toLowerCase();
    final filtered = widget.candidates
        .where((e) {
          if (q.isEmpty) return true;
          return [
            localizedExerciseSearchText(e.name),
            e.name.toLowerCase(),
            localizedEquipment(e.equipment),
            localizedMuscleNames(e.targetMuscleIds),
          ].join(' ').toLowerCase().contains(q);
        })
        .toList(growable: false);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('添加动作到本次训练', style: AppTypography.sectionTitle),
                const Spacer(),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _query,
              onChanged: (value) => setState(() => _search = value),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: '搜索动作、器械或肌群',
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: filtered.isEmpty
                  ? const Center(child: Text('没有更多可添加的动作'))
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return GlassCard(
                          borderRadius: BorderRadius.circular(18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          onTap: () => Navigator.of(context).pop(item),
                          child: Row(
                            children: [
                              ExerciseMediaStage(
                                exercise: item,
                                animate: false,
                                size: 48,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      localizedExerciseName(item.name),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodyStrong,
                                    ),
                                    Text(
                                      '${localizedEquipment(item.equipment)} · ${localizedMuscleNames(item.targetMuscleIds)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.caption.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.add_circle_outline_rounded,
                                color: colors.accent,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
