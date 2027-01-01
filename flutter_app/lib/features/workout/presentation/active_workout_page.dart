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
import '../../../core/storage/repositories.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/glass/glass_sheet.dart';
import '../../../core/ui/motion/iron_haptics.dart';
import '../../../core/ui/motion/pressable_scale.dart';
import '../../../core/ui/motion/rest_glow.dart';
import '../../analytics/domain/personal_records.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/domain/exercise_search.dart';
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
    this.editOnly = false,
    this.initialStartedAt,
  });

  final List<WorkoutRoutineExercise> exercises;
  final String? routineId;
  final WorkoutSession? existingSession;
  final String? sessionTitle;
  final bool editOnly;
  final DateTime? initialStartedAt;

  @override
  ConsumerState<ActiveWorkoutPage> createState() => _ActiveWorkoutPageState();
}

class _ActiveWorkoutPageState extends ConsumerState<ActiveWorkoutPage>
    with WidgetsBindingObserver {
  static const Uuid _uuid = Uuid();

  final GlobalKey<RestGlowState> _restGlowKey = GlobalKey<RestGlowState>();
  late final PageController _pageController;
  late final CrudRepository<WorkoutSession> _sessionsRepo;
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
  var _isSyncingPage = false;
  var _hasPendingPersist = false;
  Timer? _persistDebounce;

  bool get _isBackfill => widget.editOnly && widget.existingSession == null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionsRepo = ref.read(workoutSessionsRepositoryProvider);
    final existing = widget.existingSession;
    final initialSettings =
        ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;

    _sessionId =
        existing?.id ?? 'active-${DateTime.now().microsecondsSinceEpoch}';
    if (existing != null) {
      _startedAt = existing.startedAt;
      _endedAt = existing.endedAt;
    } else if (widget.initialStartedAt != null) {
      _startedAt = widget.initialStartedAt!.toUtc();
      _endedAt = widget.initialStartedAt!
          .add(const Duration(minutes: 45))
          .toUtc();
    } else {
      _startedAt = DateTime.now().toUtc();
      _endedAt = null;
    }
    _status = existing?.status == 'completed' || _isBackfill
        ? 'completed'
        : 'active';
    _notes = existing?.notes;
    _sleepQuality = existing?.sleepQuality;
    _energyLevel = existing?.energyLevel;
    _exercises = _orderExercises(widget.exercises, existing?.exerciseOrder);
    _sets = _restoreSets(_exercises, existing, initialSettings);
    if (widget.editOnly) {
      _current = 0;
    } else {
      final firstOpenSet = _sets.indexWhere(
        (sets) => sets.any((set) => !set.completed),
      );
      _current = firstOpenSet < 0 ? 0 : firstOpenSet;
    }
    _pageController = PageController(initialPage: _current);

    // Persist the initial active workout snapshot right away so an early OS
    // background kill or manual swipe-away never loses a started session.
    if (!widget.editOnly && _exercises.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.editOnly && _status != 'completed') {
          unawaited(_persist(status: 'active'));
        }
      });
    }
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
    AppSettings settings,
  ) {
    final defaultUnit = settings.weightUnit;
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
                    completed: _isBackfill,
                    isPerSideWeight:
                        supportsPerSideWeight(
                          exercise.exerciseSnapshot.equipment,
                        ) &&
                        settings.exerciseWeightModes[
                              exercise.exerciseSnapshot.id
                            ] ==
                            'perSide',
                  ),
              ],
    ];
  }

  bool _isPerSideForExercise(
    int exerciseIndex,
    ExerciseTemplate template,
    AppSettings settings,
  ) {
    if (!supportsPerSideWeight(template.equipment)) return false;
    final sets = _sets[exerciseIndex];
    if (sets.isNotEmpty) {
      return sets.any((set) => set.isPerSideWeight);
    }
    return settings.exerciseWeightModes[template.id] == 'perSide';
  }

  double _prefillWeightFromHistory(ExerciseSet source, bool targetPerSide) {
    if (source.isPerSideWeight == targetPerSide) return source.weight;
    return targetPerSide ? source.effectiveWeight / 2 : source.effectiveWeight;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.editOnly || _status == 'completed' || _isPausing) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _persistDebounce?.cancel();
      _hasPendingPersist = false;
      // Flush directly to storage + provider immediately so background eviction
      // or swiping the app away from Recents preserves every set and edit.
      if (mounted) {
        unawaited(_persist(status: _status));
      } else {
        unawaited(_sessionsRepo.save(_createSessionSnapshot(status: _status)));
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _persistDebounce?.cancel();
    if (_hasPendingPersist && !widget.editOnly && _status != 'completed') {
      _hasPendingPersist = false;
      unawaited(_sessionsRepo.save(_createSessionSnapshot(status: _status)));
    }
    _pageController.dispose();
    super.dispose();
  }

  void _scheduleDebouncedPersist() {
    _hasPendingPersist = true;
    _persistDebounce?.cancel();
    _persistDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted && !widget.editOnly) {
        unawaited(_persist());
      }
    });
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
    final targetCanonical = canonicalTalktoFitIdFor(exerciseId);
    final sorted = [...priorCompleted]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    for (final session in sorted) {
      final matching =
          session.sets
              .where(
                (set) =>
                    set.completed &&
                    set.reps > 0 &&
                    (set.exerciseId == exerciseId ||
                        canonicalTalktoFitIdFor(set.exerciseId) ==
                            targetCanonical),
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
    final effectiveWeight = currentSet.effectiveWeight;
    final canonicalId = canonicalTalktoFitIdFor(template.id);
    final priorPr =
        priorWeightPrs[canonicalId] ?? priorWeightPrs[template.id] ?? 0;
    final isNewPr =
        value &&
        currentSet.setType != SetType.warmup &&
        effectiveWeight > 0 &&
        effectiveWeight > priorPr;

    if (value) {
      if (isNewPr) {
        IronHaptics.prBreakthrough();
      } else {
        IronHaptics.commit();
      }
    } else {
      IronHaptics.selection();
    }

    setState(() {
      _sets[exerciseIndex][setIndex] = currentSet.copyWith(completed: value);
    });
    if (!widget.editOnly) {
      unawaited(_persist());
    }

    if (!widget.editOnly && value) {
      final restSeconds = currentSet.setType == SetType.warmup
          ? settings.warmupRestSeconds
          : (settings.exerciseRestSeconds[template.id] ??
                settings.defaultRestSeconds);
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

    if (!widget.editOnly &&
        value &&
        _isExerciseComplete(exerciseIndex) &&
        exerciseIndex < _sets.length - 1) {
      Future<void>.delayed(const Duration(milliseconds: 260), () {
        if (mounted) _goTo(exerciseIndex + 1);
      });
    }
  }

  void _updateSet(int exerciseIndex, int setIndex, ExerciseSet updated) {
    final sets = _sets[exerciseIndex];
    final previous = sets[setIndex];
    final weightChanged = (updated.weight - previous.weight).abs() > 1e-6;
    final repsChanged = updated.reps != previous.reps;
    setState(() {
      sets[setIndex] = updated;
      if (weightChanged || repsChanged) {
        for (var i = setIndex + 1; i < sets.length; i++) {
          if (!widget.editOnly && sets[i].completed) continue;
          sets[i] = sets[i].copyWith(
            weight: weightChanged ? updated.weight : sets[i].weight,
            reps: repsChanged ? updated.reps : sets[i].reps,
            unit: updated.unit,
          );
        }
      }
    });
    if (!widget.editOnly) {
      _scheduleDebouncedPersist();
    }
  }

  void _duplicateSet(int exerciseIndex, int setIndex) {
    IronHaptics.commit();
    setState(() {
      final sets = _sets[exerciseIndex];
      final source = sets[setIndex];
      sets.insert(
        setIndex + 1,
        source.copyWith(
          id: _uuid.v4(),
          completed: widget.editOnly ? source.completed : false,
        ),
      );
      for (var i = 0; i < sets.length; i++) {
        sets[i] = sets[i].copyWith(setIndex: i);
      }
    });
    if (!widget.editOnly) {
      unawaited(_persist());
    }
  }

  Future<void> _toggleExerciseWeightMode(
    int exerciseIndex,
    AppSettings settings,
  ) async {
    final template = _exercises[exerciseIndex].exerciseSnapshot;
    if (!supportsPerSideWeight(template.equipment)) return;
    HapticFeedback.selectionClick();
    final currentPerSide = _isPerSideForExercise(
      exerciseIndex,
      template,
      settings,
    );
    final nextPerSide = !currentPerSide;
    setState(() {
      final sets = _sets[exerciseIndex];
      for (var i = 0; i < sets.length; i++) {
        sets[i] = sets[i].copyWith(isPerSideWeight: nextPerSide);
      }
    });
    await ref
        .read(appSettingsProvider.notifier)
        .setExerciseWeightMode(
          settings,
          template.id,
          nextPerSide ? 'perSide' : 'total',
        );
    if (!widget.editOnly) {
      unawaited(_persist());
    }
  }

  void _addSet(int exerciseIndex, AppSettings settings) {
    HapticFeedback.selectionClick();
    setState(() {
      final sets = _sets[exerciseIndex];
      final template = _exercises[exerciseIndex].exerciseSnapshot;
      final reference = sets.isNotEmpty ? sets.last : null;
      final isPerSide =
          reference?.isPerSideWeight ??
          _isPerSideForExercise(exerciseIndex, template, settings);
      sets.add(
        ExerciseSet(
          id: _uuid.v4(),
          exerciseId: template.id,
          setIndex: sets.length,
          reps: reference?.reps ?? _exercises[exerciseIndex].defaultReps,
          weight: reference?.weight ?? _exercises[exerciseIndex].defaultWeight,
          unit: settings.weightUnit,
          completed: _isBackfill,
          setType: reference?.setType == SetType.warmup
              ? SetType.working
              : (reference?.setType ?? SetType.working),
          isPerSideWeight: isPerSide,
        ),
      );
    });
    if (!widget.editOnly) {
      unawaited(_persist());
    }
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
    if (!widget.editOnly) {
      unawaited(_persist());
    }
  }

  void _prefillFromHistory(
    int exerciseIndex,
    List<ExerciseSet> historySets,
    AppSettings settings,
  ) {
    if (historySets.isEmpty) return;
    HapticFeedback.selectionClick();
    final template = _exercises[exerciseIndex].exerciseSnapshot;
    final targetPerSide = _isPerSideForExercise(
      exerciseIndex,
      template,
      settings,
    );
    setState(() {
      final currentSets = _sets[exerciseIndex];
      final preservedCompleted = widget.editOnly
          ? const <ExerciseSet>[]
          : currentSets.where((set) => set.completed).toList(growable: false);
      final reusableUncompleted = widget.editOnly
          ? currentSets
          : currentSets.where((set) => !set.completed).toList(growable: false);

      final nextSets = <ExerciseSet>[...preservedCompleted];
      final startIndex = preservedCompleted.length;
      for (var i = startIndex; i < historySets.length; i++) {
        final source = historySets[i];
        final reusableOffset = i - startIndex;
        final existing = reusableOffset < reusableUncompleted.length
            ? reusableUncompleted[reusableOffset]
            : null;
        nextSets.add(
          ExerciseSet(
            id: existing?.id ?? _uuid.v4(),
            exerciseId: template.id,
            setIndex: nextSets.length,
            reps: source.reps,
            weight: _prefillWeightFromHistory(source, targetPerSide),
            unit: settings.weightUnit,
            completed: existing?.completed ?? _isBackfill,
            setType: source.setType,
            isPerSideWeight: targetPerSide,
          ),
        );
      }

      for (var i = 0; i < nextSets.length; i++) {
        nextSets[i] = nextSets[i].copyWith(setIndex: i);
      }
      _sets[exerciseIndex] = nextSets;
    });
    if (!widget.editOnly) {
      unawaited(_persist());
    }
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

  bool _isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  WorkoutSession _createSessionSnapshot({
    String? status,
    int? sleepQuality,
    int? energyLevel,
    String? notes,
  }) {
    final nextStatus = status ?? _status;
    final DateTime? endedAt;
    if (nextStatus == 'completed') {
      final candidateEnd = _endedAt;
      if (candidateEnd != null &&
          !candidateEnd.isBefore(_startedAt) &&
          candidateEnd.difference(_startedAt) <= const Duration(hours: 6)) {
        endedAt = candidateEnd;
      } else if (widget.editOnly ||
          !_isSameLocalDay(_startedAt, DateTime.now())) {
        // Keep backfilled, edited, or past-day workouts strictly anchored to
        // their own workout date instead of stamping `DateTime.now()`.
        endedAt = _startedAt.add(const Duration(minutes: 45));
      } else {
        endedAt = DateTime.now().toUtc();
      }
    } else {
      endedAt = null;
    }
    return WorkoutSession(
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
  }

  Future<WorkoutSession> _buildAndPersistSession({
    String? status,
    int? sleepQuality,
    int? energyLevel,
    String? notes,
  }) async {
    _persistDebounce?.cancel();
    _hasPendingPersist = false;
    final nextStatus = status ?? _status;
    _status = nextStatus;
    final session = _createSessionSnapshot(
      status: nextStatus,
      sleepQuality: sleepQuality,
      energyLevel: energyLevel,
      notes: notes,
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
    IronHaptics.dodgeReturn();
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
    if (!widget.editOnly) {
      unawaited(_persist());
    }
  }

  Future<void> _deleteExercise(String exerciseId) async {
    if (_exercises.length <= 1) {
      if (_isDragging) setState(() => _isDragging = false);
      return;
    }
    final index = _exercises.indexWhere(
      (exercise) => exercise.exerciseSnapshot.id == exerciseId,
    );
    if (index < 0) {
      if (_isDragging) setState(() => _isDragging = false);
      return;
    }
    setState(() {
      _isDragging = false;
      _exercises.removeAt(index);
      _sets.removeAt(index);
      if (_current >= _exercises.length) {
        _current = _exercises.length - 1;
      } else if (index < _current) {
        _current -= 1;
      }
    });
    _syncPageAfterListChange();
    if (!widget.editOnly) {
      await _persist();
    }
  }

  void _syncPageAfterListChange([int? targetIndex]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      final desired = (targetIndex ?? _current).clamp(0, _exercises.length - 1);
      final page = _pageController.page?.round();
      _isSyncingPage = true;
      try {
        if (page != desired) {
          _pageController.jumpToPage(desired);
        }
      } finally {
        _isSyncingPage = false;
      }
      if (_current != desired) {
        setState(() => _current = desired);
      }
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
    final browsable = mergeBrowsableExercises(dataset: dataset, saved: saved);
    final byId = <String, ExerciseTemplate>{
      for (final e in browsable) e.id: e,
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
      pinnedIds: canonicalPinnedIds(settings.pinnedExerciseIds),
      usageStats: computeExerciseUsageStats(sessions),
    );
    if (replacement == null || !mounted) return;
    if (replacement.id == currentTemplate.id) return;

    await _ensureTemplatePersisted(replacement);
    if (!mounted) return;

    final priorCompleted = _priorCompletedSessions(sessions);
    final historySets = _lastCompletedSetsFor(replacement.id, priorCompleted);
    final replacementPerSide =
        supportsPerSideWeight(replacement.equipment) &&
        settings.exerciseWeightModes[replacement.id] == 'perSide';
    final prefillWeight = historySets.isNotEmpty
        ? _prefillWeightFromHistory(historySets.last, replacementPerSide)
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
                  ? _prefillWeightFromHistory(
                      historySets[i],
                      replacementPerSide,
                    )
                  : prefillWeight,
              unit: settings.weightUnit,
              isPerSideWeight: replacementPerSide,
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
                ? _prefillWeightFromHistory(historySets[i], replacementPerSide)
                : prefillWeight,
            unit: settings.weightUnit,
            isPerSideWeight: replacementPerSide,
          ),
      ];

      final insertIndex = exerciseIndex + 1;
      setState(() {
        _sets[exerciseIndex] = completedSets;
        _exercises.insert(insertIndex, newExercise);
        _sets.insert(insertIndex, newSets);
        _current = insertIndex;
      });
      _syncPageAfterListChange(insertIndex);
    }

    if (!widget.editOnly) {
      await _persist();
    }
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
      pinnedIds: canonicalPinnedIds(settings.pinnedExerciseIds),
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
    final pickedPerSide =
        supportsPerSideWeight(picked.equipment) &&
        settings.exerciseWeightModes[picked.id] == 'perSide';
    final prefillWeight = historySets.isNotEmpty
        ? _prefillWeightFromHistory(historySets.last, pickedPerSide)
        : 0.0;
    final prefillReps = historySets.isNotEmpty
        ? historySets.last.reps
        : picked.defaultReps;
    final setCount = picked.defaultSets;

    final nextIndex = _exercises.length;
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
                ? _prefillWeightFromHistory(historySets[i], pickedPerSide)
                : prefillWeight,
            unit: settings.weightUnit,
            completed: _isBackfill,
            isPerSideWeight: pickedPerSide,
          ),
      ]);
      _current = nextIndex;
    });
    _syncPageAfterListChange(nextIndex);
    if (!widget.editOnly) {
      await _persist();
    }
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

  Future<void> _saveEditedSession() async {
    if (_isPausing) return;
    _isPausing = true;
    try {
      await _persist(
        status: widget.existingSession?.status ?? 'completed',
      );
      if (!mounted) return;
      IronHaptics.commit();
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(_isBackfill ? '已补记训练记录' : '已保存训练修改')),
        );
      _popIfPossible();
    } finally {
      _isPausing = false;
    }
  }

  Future<void> _pickSessionDate() async {
    final currentLocal = _startedAt.toLocal();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(
        currentLocal.year,
        currentLocal.month,
        currentLocal.day,
      ),
      firstDate: DateTime(2018),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked == null || !mounted) return;
    final isToday =
        picked.year == now.year &&
        picked.month == now.month &&
        picked.day == now.day;
    final duration = (_endedAt != null &&
            !_endedAt!.isBefore(_startedAt) &&
            _endedAt!.difference(_startedAt) <= const Duration(hours: 6))
        ? _endedAt!.difference(_startedAt)
        : const Duration(minutes: 45);
    final DateTime nextStartLocal;
    if (isToday) {
      final candidate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        currentLocal.hour,
        currentLocal.minute,
      );
      final maxStart = now.subtract(duration);
      final dayStart = DateTime(picked.year, picked.month, picked.day);
      nextStartLocal = candidate.isAfter(maxStart)
          ? (maxStart.isBefore(dayStart) ? dayStart : maxStart)
          : candidate;
    } else {
      nextStartLocal = DateTime(
        picked.year,
        picked.month,
        picked.day,
        currentLocal.hour,
        currentLocal.minute,
      );
    }
    setState(() {
      _startedAt = nextStartLocal.toUtc();
      _endedAt = nextStartLocal.add(duration).toUtc();
    });
  }

  Future<void> _editSessionNotesAndCheckin() async {
    final result = await showIronGlassSheet<({int? sleep, int? energy, String? notes})>(
      context: context,
      builder: (_) => _SessionNotesAndCheckinSheet(
        initialSleep: _sleepQuality,
        initialEnergy: _energyLevel,
        initialNotes: _notes,
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _sleepQuality = result.sleep;
        _energyLevel = result.energy;
        _notes = result.notes;
      });
    }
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
    final titleText = _isBackfill
        ? (widget.sessionTitle?.trim().isNotEmpty == true
              ? widget.sessionTitle!
              : '补记训练记录')
        : widget.editOnly
        ? '修改训练记录'
        : (widget.sessionTitle?.trim().isNotEmpty == true
              ? widget.sessionTitle!
              : '正在训练');

    if (!widget.editOnly) {
      ref.listen<RestTimerState>(restTimerProvider, (previous, next) {
        if (previous != null && !previous.justFinished && next.justFinished) {
          _restGlowKey.currentState?.flash();
        }
      });
    }

    return PopScope(
      canPop: widget.editOnly,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !widget.editOnly) {
          unawaited(_pauseWorkout());
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: widget.editOnly ? '取消修改' : '暂停并返回',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.editOnly ? _popIfPossible : _pauseWorkout,
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titleText),
                  Text(
                    _isBackfill
                        ? '补记训练 · 不触发计时'
                        : widget.editOnly
                        ? '编辑模式 · 不触发计时'
                        : '逐组完成，动作会自动推进',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
              actions: widget.editOnly
                  ? [
                      TextButton.icon(
                        key: const Key('edit-workout-date-button'),
                        onPressed: _pickSessionDate,
                        icon: const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(
                          '${_startedAt.toLocal().month}/${_startedAt.toLocal().day}',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _editSessionNotesAndCheckin,
                        icon: const Icon(Icons.rate_review_outlined, size: 18),
                        label: const Text('自评'),
                      ),
                    ]
                  : [
                      IconButton(
                        tooltip: '暂停并退出训练',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _pauseWorkout,
                      ),
                    ],
            ),
            body: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerUp: (_) {
                if (_isDragging) {
                  setState(() => _isDragging = false);
                }
              },
              onPointerCancel: (_) {
                if (_isDragging) {
                  setState(() => _isDragging = false);
                }
              },
              child: Column(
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
                          onDragStarted: () {
                            if (!_isDragging) {
                              setState(() => _isDragging = true);
                            }
                          },
                          onDragEnded: () {
                            if (_isDragging && mounted) {
                              setState(() => _isDragging = false);
                            }
                          },
                        ),
                        Expanded(
                          child: PageView.builder(
                            controller: _pageController,
                            itemCount: _exercises.length,
                            onPageChanged: (index) {
                              if (!_isSyncingPage && _current != index) {
                                setState(() => _current = index);
                              }
                            },
                            itemBuilder: (context, index) {
                              final template =
                                  _exercises[index].exerciseSnapshot;
                              final restSeconds =
                                  settings.exerciseRestSeconds[template.id] ??
                                  settings.defaultRestSeconds;
                              final lastHistory = _lastCompletedSetsFor(
                                template.id,
                                priorCompleted,
                              );
                              final isPerSideWeight = _isPerSideForExercise(
                                index,
                                template,
                                settings,
                              );
                              return _ExerciseCard(
                                key: ValueKey('${template.id}-$index'),
                                template: template,
                                sets: _sets[index],
                                weightUnit: settings.weightUnit,
                                restSeconds: restSeconds,
                                lastHistorySets: lastHistory,
                                priorWeightPrKg:
                                    priorWeightPrs[canonicalTalktoFitIdFor(
                                      template.id,
                                    )] ??
                                    priorWeightPrs[template.id] ??
                                    0,
                                supportsPerSide: supportsPerSideWeight(
                                  template.equipment,
                                ),
                                isPerSideWeight: isPerSideWeight,
                                editOnly: widget.editOnly,
                                onToggleWeightMode: () =>
                                    _toggleExerciseWeightMode(index, settings),
                                onOpenDemo: () => showExerciseDetailSheet(
                                  context: context,
                                  exercise: template,
                                ),
                                onEditRest: () => _editExerciseRestDuration(
                                  template,
                                  settings,
                                ),
                                onSwap: () => _swapExercise(index),
                                onPrefillLast: () => _prefillFromHistory(
                                  index,
                                  lastHistory,
                                  settings,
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
                                onAddSet: () => _addSet(index, settings),
                                onDuplicateSet: (setIndex) =>
                                    _duplicateSet(index, setIndex),
                                onRemoveSet: (setIndex) =>
                                    _removeSet(index, setIndex),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.editOnly)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(12, 4, 12, 4),
                      child: RestTimerCapsule(),
                    ),
                  _WorkoutActionBar(
                    editOnly: widget.editOnly,
                    isBackfill: _isBackfill,
                    onPause: widget.editOnly ? _popIfPossible : _pauseWorkout,
                    onComplete: widget.editOnly
                        ? _saveEditedSession
                        : _finishWorkout,
                  ),
                ],
              ),
            ),
          ),
          if (!widget.editOnly) RestGlow(key: _restGlowKey),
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
  final ScrollController _scrollController = ScrollController();
  String? _draggedId;
  String? _hoveredTargetId;

  @override
  void initState() {
    super.initState();
    _scrollToCurrent();
  }

  @override
  void didUpdateWidget(covariant _WorkoutSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isDragging) {
      _draggedId = null;
      _hoveredTargetId = null;
    }
    if (widget.current != oldWidget.current ||
        widget.exercises.length != oldWidget.exercises.length) {
      _scrollToCurrent();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final itemExtent = 86.0; // 76 card height + 10 separator
      final targetTop = widget.current * itemExtent;
      final maxExtent = _scrollController.position.maxScrollExtent;
      final viewport = _scrollController.position.viewportDimension;
      final centered = (targetTop - viewport * 0.35).clamp(0.0, maxExtent);
      _scrollController.animateTo(
        centered,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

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
              controller: _scrollController,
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
                    onDragCompleted: _endDrag,
                    onDraggableCanceled: (_, _) => _endDrag(),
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
                      onAcceptWithDetails: (details) {
                        _endDrag();
                        widget.onDelete(details.data);
                      },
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
    final showAurora = selected || highlighted;
    final thumbPath = talktofitThumbAssetPath(
      template,
      legacyAliases: legacyExerciseAliases,
    );
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (76 * dpr).round().clamp(96, 256);
    final fallbackPath = template.mediaImagePath?.trim();
    final resolvedAssetPath =
        thumbPath ??
        (fallbackPath != null && fallbackPath.isNotEmpty ? fallbackPath : null);
    final card = Container(
      height: 76,
      decoration: BoxDecoration(
        color: resolvedAssetPath != null
            ? const Color(0xFF101724)
            : colors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: showAurora ? null : Border.all(color: colors.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (resolvedAssetPath != null)
            Image.asset(
              resolvedAssetPath,
              fit: BoxFit.cover,
              cacheWidth: cachePx,
              cacheHeight: cachePx,
              gaplessPlayback: true,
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
    return _AuroraBorderFrame(active: showAurora, child: card);
  }
}

class _AuroraBorderFrame extends StatefulWidget {
  const _AuroraBorderFrame({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_AuroraBorderFrame> createState() => _AuroraBorderFrameState();
}

class _AuroraBorderFrameState extends State<_AuroraBorderFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3400),
  );

  bool _shouldAnimate(BuildContext context) {
    if (!widget.active) return false;
    if (MediaQuery.disableAnimationsOf(context)) return false;
    // Keep WidgetTester pumpAndSettle finite while still rendering the aurora ring.
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return false;
    }
    return true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _AuroraBorderFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    if (_shouldAnimate(context)) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = widget.active ? 0.18 : 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => CustomPaint(
        foregroundPainter: _AuroraBorderPainter(
          angle: _controller.value * 2 * math.pi,
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}

class _AuroraBorderPainter extends CustomPainter {
  const _AuroraBorderPainter({required this.angle});

  final double angle;

  static const List<Color> _auroraColors = <Color>[
    Color(0xFF38BDF8),
    Color(0xFF34D399),
    Color(0xFFA78BFA),
    Color(0xFFF472B6),
    Color(0xFF38BDF8),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(1.3),
      const Radius.circular(16),
    );
    final shader = SweepGradient(
      colors: _auroraColors,
      transform: GradientRotation(angle),
    ).createShader(rect);

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..shader = shader
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
    canvas.drawRRect(rrect, glowPaint);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..shader = shader;
    canvas.drawRRect(rrect, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _AuroraBorderPainter oldDelegate) =>
      oldDelegate.angle != angle;
}

class _WorkoutActionBar extends StatelessWidget {
  const _WorkoutActionBar({
    required this.onPause,
    required this.onComplete,
    this.editOnly = false,
    this.isBackfill = false,
  });

  final VoidCallback onPause;
  final VoidCallback onComplete;
  final bool editOnly;
  final bool isBackfill;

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
              icon: Icon(editOnly ? Icons.close_rounded : Icons.pause_rounded),
              label: Text(editOnly ? '取消' : '暂停'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PressableScale(
              pressedScale: 0.96,
              haptic: true,
              heavyHaptic: true,
              accentGlow: true,
              glowBorderRadius: BorderRadius.circular(999),
              child: FilledButton.icon(
                onPressed: onComplete,
                icon: const Icon(Icons.check_rounded),
                label: Text(
                  isBackfill
                      ? '保存补记'
                      : editOnly
                      ? '保存修改'
                      : '完成训练',
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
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
    required this.supportsPerSide,
    required this.isPerSideWeight,
    required this.editOnly,
    required this.onToggleWeightMode,
    required this.onOpenDemo,
    required this.onEditRest,
    required this.onSwap,
    required this.onPrefillLast,
    required this.onSetChanged,
    required this.onSetUpdated,
    required this.onAddSet,
    required this.onDuplicateSet,
    required this.onRemoveSet,
  });

  final ExerciseTemplate template;
  final List<ExerciseSet> sets;
  final WeightUnit weightUnit;
  final int restSeconds;
  final List<ExerciseSet> lastHistorySets;
  final double priorWeightPrKg;
  final bool supportsPerSide;
  final bool isPerSideWeight;
  final bool editOnly;
  final VoidCallback onToggleWeightMode;
  final VoidCallback onOpenDemo;
  final VoidCallback onEditRest;
  final VoidCallback onSwap;
  final VoidCallback onPrefillLast;
  final void Function(int, bool) onSetChanged;
  final void Function(int, ExerciseSet) onSetUpdated;
  final VoidCallback onAddSet;
  final ValueChanged<int> onDuplicateSet;
  final ValueChanged<int> onRemoveSet;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final equipmentLabel = localizedEquipment(template.equipment);
    final musclesLabel = localizedMuscleNames(template.targetMuscleIds);

    final topHistorySet = lastHistorySets.isEmpty
        ? null
        : lastHistorySets.reduce(
            (best, candidate) => candidate.effectiveWeight > best.effectiveWeight
                ? candidate
                : best,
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
                      if (!editOnly)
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
                      if (supportsPerSide)
                        FilterChip(
                          avatar: Icon(
                            Icons.balance_rounded,
                            size: 16,
                            color: isPerSideWeight
                                ? colors.accent
                                : colors.textSecondary,
                          ),
                          label: Text(isPerSideWeight ? '单边重量 ×2' : '合并重量'),
                          selected: isPerSideWeight,
                          selectedColor: colors.accent.withValues(alpha: 0.16),
                          side: BorderSide(
                            color: isPerSideWeight
                                ? colors.accent
                                : colors.cardBorder,
                          ),
                          onSelected: (_) => onToggleWeightMode(),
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
                              '${topHistorySet.isPerSideWeight
                                  ? '上次：单边 ${formatWeightLabel(topHistorySet.weight, weightUnit)}（总 ${formatWeightLabel(topHistorySet.effectiveWeight, weightUnit)}） × ${topHistorySet.reps}'
                                  : '上次：${formatWeightLabel(topHistorySet.effectiveWeight, weightUnit)} × ${topHistorySet.reps}'}${lastHistorySets.length > 1 ? ' · 共 ${lastHistorySets.length} 组' : ''}',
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
                  sets[index].effectiveWeight > 0 &&
                  sets[index].effectiveWeight > priorWeightPrKg,
              canDelete: sets.length > 1,
              onChanged: (set) => onSetUpdated(index, set),
              onCompletedChanged: (value) => onSetChanged(index, value),
              onDuplicate: () => onDuplicateSet(index),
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
    final filtered = searchExercises(
      candidates: widget.candidates,
      query: _search,
    );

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

class _SessionNotesAndCheckinSheet extends StatefulWidget {
  const _SessionNotesAndCheckinSheet({
    required this.initialSleep,
    required this.initialEnergy,
    required this.initialNotes,
  });

  final int? initialSleep;
  final int? initialEnergy;
  final String? initialNotes;

  @override
  State<_SessionNotesAndCheckinSheet> createState() =>
      _SessionNotesAndCheckinSheetState();
}

class _SessionNotesAndCheckinSheetState
    extends State<_SessionNotesAndCheckinSheet> {
  late final TextEditingController _notesController;
  late int? _sleep;
  late int? _energy;

  @override
  void initState() {
    super.initState();
    _sleep = widget.initialSleep;
    _energy = widget.initialEnergy;
    _notesController = TextEditingController(text: widget.initialNotes ?? '');
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('训练自评与备注', style: AppTypography.sectionTitle),
            const SizedBox(height: 12),
            Text('睡眠质量 (1-5)', style: AppTypography.label),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (var s = 1; s <= 5; s++)
                  ChoiceChip(
                    label: Text('$s 分'),
                    selected: _sleep == s,
                    selectedColor: colors.accent.withValues(alpha: 0.2),
                    onSelected: (_) => setState(
                      () => _sleep = _sleep == s ? null : s,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('精力状态 (1-5)', style: AppTypography.label),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (var e = 1; e <= 5; e++)
                  ChoiceChip(
                    label: Text('$e 分'),
                    selected: _energy == e,
                    selectedColor: colors.accent.withValues(alpha: 0.2),
                    onSelected: (_) => setState(
                      () => _energy = _energy == e ? null : e,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '训练备注',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () {
                final trimmed = _notesController.text.trim();
                Navigator.of(context).pop((
                  sleep: _sleep,
                  energy: _energy,
                  notes: trimmed.isEmpty ? null : trimmed,
                ));
              },
              child: const Text('应用到本次修改'),
            ),
          ],
        ),
      ),
    );
  }
}
