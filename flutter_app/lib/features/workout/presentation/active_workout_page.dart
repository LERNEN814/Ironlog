import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/exercise_set.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_routine_template.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';

import 'package:uuid/uuid.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'routine_name_dialog.dart';

class ActiveWorkoutPage extends ConsumerStatefulWidget {
  const ActiveWorkoutPage({
    super.key,
    required this.exercises,
    this.routineId,
    this.existingSession,
  });

  final List<WorkoutRoutineExercise> exercises;
  final String? routineId;

  /// An existing session is supplied when a paused workout is resumed or a
  /// completed workout is opened for editing.
  final WorkoutSession? existingSession;

  @override
  ConsumerState<ActiveWorkoutPage> createState() => _ActiveWorkoutPageState();
}

class _ActiveWorkoutPageState extends ConsumerState<ActiveWorkoutPage> {
  late final PageController _pageController;
  late List<WorkoutRoutineExercise> _exercises;
  late List<List<ExerciseSet>> _sets;
  late String _sessionId;
  late DateTime _startedAt;
  DateTime? _endedAt;
  late String _status;
  var _current = 0;
  var _isDragging = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingSession;
    _sessionId =
        existing?.id ?? 'active-${DateTime.now().microsecondsSinceEpoch}';
    _startedAt = existing?.startedAt ?? DateTime.now().toUtc();
    _endedAt = existing?.endedAt;
    // Opening a paused session resumes it. Completed sessions remain completed
    // while their set values are edited.
    _status = existing?.status == 'completed' ? 'completed' : 'active';
    _exercises = _orderExercises(widget.exercises, existing?.exerciseOrder);
    _sets = _restoreSets(_exercises, existing);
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
    // Keep newly added actions that were not part of the saved session.
    ordered.addAll(byId.values);
    return ordered;
  }

  List<List<ExerciseSet>> _restoreSets(
    List<WorkoutRoutineExercise> exercises,
    WorkoutSession? existing,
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
                    id: const Uuid().v4(),
                    exerciseId: exercise.exerciseSnapshot.id,
                    setIndex: index,
                    reps: exercise.defaultReps,
                    weight: exercise.defaultWeight,
                  ),
              ],
    ];
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool _complete(int index) => _sets[index].every((set) => set.completed);

  void _goTo(int index) {
    if (index < 0 ||
        index >= _exercises.length ||
        !_pageController.hasClients) {
      return;
    }
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleSet(int exerciseIndex, int setIndex, bool value) {
    setState(() {
      final sets = _sets[exerciseIndex];
      sets[setIndex] = sets[setIndex].copyWith(completed: value);
    });
    _persist();
    if (value && _complete(exerciseIndex) && exerciseIndex < _sets.length - 1) {
      Future<void>.delayed(const Duration(milliseconds: 260), () {
        if (mounted) _goTo(exerciseIndex + 1);
      });
    }
  }

  void _updateSet(int exerciseIndex, int setIndex, ExerciseSet updated) {
    setState(() {
      _sets[exerciseIndex][setIndex] = updated;
    });
    _persist();
  }

  Future<void> _persist({String? status}) async {
    final nextStatus = status ?? _status;
    _status = nextStatus;
    final session = WorkoutSession(
      id: _sessionId,
      startedAt: _startedAt,
      endedAt: nextStatus == 'completed'
          ? (_endedAt ?? DateTime.now().toUtc())
          : null,
      status: nextStatus,
      exerciseOrder: _exercises
          .map((exercise) => exercise.exerciseSnapshot.id)
          .toList(),
      templateId: widget.routineId ?? widget.existingSession?.templateId,
      notes: widget.existingSession?.notes,
      schemaVersion: widget.existingSession?.schemaVersion ?? 1,
      sets: [for (final sets in _sets) ...sets],
    );
    await ref.read(workoutSessionsProvider.notifier).save(session);
  }

  Future<void> _pauseWorkout() async {
    // Opening a completed record for inspection should not silently turn it
    // into a paused record when the user leaves without changing a set.
    await _persist(status: _status == 'completed' ? 'completed' : 'paused');
    if (!mounted) return;
    Navigator.of(context).maybePop();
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
      // The target card denotes the final slot. Removing the source first
      // keeps moves in both directions symmetric: dragging A onto B makes B
      // yield A's old slot and A take B's slot.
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
    // Persist immediately so a paused/backgrounded workout cannot lose a
    // reorder that happened during a drag hover.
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

  @override
  Widget build(BuildContext context) {
    if (_exercises.isEmpty) {
      return const Scaffold(body: Center(child: Text('请先选择动作')));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('正在训练'),
            Text('逐组完成，动作会自动推进', style: TextStyle(fontSize: 12)),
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
                  onDragStarted: () => setState(() => _isDragging = true),
                  onDragEnded: () => setState(() => _isDragging = false),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _exercises.length,
                    onPageChanged: (index) => setState(() => _current = index),
                    itemBuilder: (context, index) => _ExerciseCard(
                      key: ValueKey(_exercises[index].exerciseSnapshot.id),
                      template: _exercises[index].exerciseSnapshot,
                      sets: _sets[index],
                      onSetChanged: (setIndex, value) =>
                          _toggleSet(index, setIndex, value),
                      onSetUpdated: (setIndex, set) =>
                          _updateSet(index, setIndex, set),
                    ),
                  ),
                ),
              ],
            ),
          ),
          _WorkoutActionBar(onPause: _pauseWorkout, onComplete: _finishWorkout),
        ],
      ),
    );
  }

  Future<void> _finishWorkout() async {
    if (_sets.every((sets) => sets.every((set) => set.completed))) {
      await _persist(status: 'completed');
      if (!mounted) return;
      await _offerPinTemplate();
      return;
    }
    final finishAnyway = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('完成本次训练？'),
        content: const Text('仍有未勾选的训练组，完成后这些组会保留为未完成。'),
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
    if (finishAnyway != true) return;
    await _persist(status: 'completed');
    if (!mounted) return;
    await _offerPinTemplate();
  }

  Future<void> _offerPinTemplate() async {
    final shouldPin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('固定为训练模板？'),
        content: const Text('之后可以从训练页直接使用本次动作、组数、次数和重量。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('稍后'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('固定模板'),
          ),
        ],
      ),
    );
    if (shouldPin != true) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    if (!mounted) return;
    final name = await _askRoutineName();
    if (name == null) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    if (!mounted) return;
    final now = DateTime.now().toUtc();
    final snapshots = <WorkoutRoutineExercise>[];
    for (
      var exerciseIndex = 0;
      exerciseIndex < _exercises.length;
      exerciseIndex++
    ) {
      final source = _exercises[exerciseIndex];
      final sets = _sets[exerciseIndex];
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
    await ref
        .read(workoutRoutineTemplatesProvider.notifier)
        .save(
          WorkoutRoutineTemplate(
            id: const Uuid().v4(),
            name: name,
            sourceSessionId: _sessionId,
            exercises: snapshots,
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已固定为训练模板。')));
    Navigator.of(context).maybePop();
  }

  Future<String?> _askRoutineName() async {
    return showDialog<String>(
      context: context,
      builder: (_) => const RoutineNameDialog(),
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
    return Container(
      width: 88,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        border: Border(right: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
              itemCount: widget.exercises.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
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
                      // Reorder as soon as the pointer enters a neighboring
                      // card. The target yields its slot immediately, which
                      // creates the magnetic push/repel behavior while the
                      // drag is still active.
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
    final colorScheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 76,
      decoration: BoxDecoration(
        color: highlighted
            ? colorScheme.primaryContainer
            : selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected || highlighted
              ? colorScheme.primary
              : Colors.transparent,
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
              child: Text('$done/$total', style: const TextStyle(fontSize: 11)),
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
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onPause,
              icon: const Icon(Icons.pause_rounded),
              label: const Text('暂停'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: onComplete,
              icon: const Icon(Icons.check_rounded),
              label: const Text('完成'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: colorScheme.primary,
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
    required this.onSetChanged,
    required this.onSetUpdated,
  });

  final ExerciseTemplate template;
  final List<ExerciseSet> sets;
  final void Function(int, bool) onSetChanged;
  final void Function(int, ExerciseSet) onSetUpdated;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(14, 14, 18, 32),
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (template.mediaGifPath != null)
            AspectRatio(
              aspectRatio: 1.75,
              child: Image.asset(
                template.mediaGifPath!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizedExerciseName(template.name),
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  '${localizedEquipment(template.equipment)} · ${localizedMuscleNames(template.targetMuscleIds)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (template.instructionSteps.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(template.instructionSteps.first),
                ],
              ],
            ),
          ),
          for (var index = 0; index < sets.length; index++)
            _SetRow(
              index: index,
              set: sets[index],
              onChanged: (set) => onSetUpdated(index, set),
              onCompleted: (value) => onSetChanged(index, value),
            ),
        ],
      ),
    ),
  );
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.index,
    required this.set,
    required this.onChanged,
    required this.onCompleted,
  });

  final int index;
  final ExerciseSet set;
  final ValueChanged<ExerciseSet> onChanged;
  final ValueChanged<bool> onCompleted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
    child: Row(
      children: [
        CircleAvatar(radius: 16, child: Text('${index + 1}')),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            initialValue: set.weight == 0 ? '' : set.weight.toString(),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: '重量 kg',
              isDense: true,
            ),
            onChanged: (value) =>
                onChanged(set.copyWith(weight: double.tryParse(value) ?? 0)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            initialValue: '${set.reps}',
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '次数', isDense: true),
            onChanged: (value) =>
                onChanged(set.copyWith(reps: int.tryParse(value) ?? set.reps)),
          ),
        ),
        Checkbox(
          value: set.completed,
          onChanged: (value) => onCompleted(value ?? false),
        ),
      ],
    ),
  );
}
