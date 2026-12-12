import 'package:flutter/material.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_routine_template.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../exercises/presentation/exercise_media_thumbnail.dart';

/// Lets a user compose one workout without first creating a persistent
/// single-exercise template. The selected values become the starting defaults
/// for [ActiveWorkoutPage].
class WorkoutSetupPage extends StatefulWidget {
  const WorkoutSetupPage({
    super.key,
    required this.availableExercises,
    this.libraryExercises = const <ExerciseTemplate>[],
    this.onRemoveLibraryExercise,
  });

  /// The complete bundled catalog. It is rendered only after the user opens
  /// the “全部动作” section, keeping this first step lightweight.
  final List<ExerciseTemplate> availableExercises;

  /// Exercises used or saved before. They are shown as a quick picker.
  final List<ExerciseTemplate> libraryExercises;

  /// Removes a reusable action snapshot without touching workout history.
  final Future<void> Function(ExerciseTemplate exercise)?
  onRemoveLibraryExercise;

  @override
  State<WorkoutSetupPage> createState() => _WorkoutSetupPageState();
}

class _WorkoutSetupPageState extends State<WorkoutSetupPage> {
  final _query = TextEditingController();
  final _drafts = <String, _WorkoutDraft>{};
  String _search = '';
  String? _bodyPart;
  String? _equipment;
  var _showAllExercises = false;
  var _showLibraryExercises = false;
  final Set<String> _removedLibraryIds = <String>{};

  @override
  void dispose() {
    _query.dispose();
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  List<ExerciseTemplate> get _libraryExercises {
    final byId = <String, ExerciseTemplate>{};
    for (final exercise in widget.libraryExercises) {
      if (_removedLibraryIds.contains(exercise.id)) continue;
      byId[exercise.id] = exercise;
    }
    return byId.values.toList(growable: false);
  }

  List<ExerciseTemplate> get _filteredExercises {
    final query = _search.trim().toLowerCase();
    return widget.availableExercises
        .where(
          (exercise) =>
              (_bodyPart == null ||
                  exercise.bodyPart?.trim().toLowerCase() == _bodyPart) &&
              (_equipment == null ||
                  exercise.equipment?.trim().toLowerCase() == _equipment) &&
              (query.isEmpty ||
                  localizedExerciseSearchText(exercise.name).contains(query) ||
                  localizedEquipment(exercise.equipment)
                      .toLowerCase()
                      .contains(query) ||
                  exercise.equipment?.toLowerCase().contains(query) == true ||
                  exercise.targetMuscleIds.any(
                    (muscle) =>
                        muscle.toLowerCase().contains(query) ||
                        localizedMuscleName(muscle)
                            .toLowerCase()
                            .contains(query),
                  )),
        )
        .toList(growable: false);
  }

  void _toggleExercise(ExerciseTemplate exercise) {
    setState(() {
      final existing = _drafts.remove(exercise.id);
      if (existing != null) {
        existing.dispose();
      } else {
        _drafts[exercise.id] = _WorkoutDraft(exercise);
      }
    });
  }

  void _clearAllFilters() {
    setState(() {
      _bodyPart = null;
      _equipment = null;
      _search = '';
      _query.clear();
    });
  }

  Future<void> _confirmRemoveLibraryExercise(ExerciseTemplate exercise) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除动作库记录？'),
        content: Text(
          '删除“${localizedExerciseName(exercise.name)}”不会影响已完成的训练记录。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final remove = widget.onRemoveLibraryExercise;
    if (remove == null) return;
    try {
      await remove(exercise);
      if (!mounted) return;
      setState(() => _removedLibraryIds.add(exercise.id));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('已从动作库删除。')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('删除失败，请稍后重试。')));
    }
  }

  void _start() {
    if (_drafts.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('至少添加一个动作后才能开始训练。')));
      return;
    }
    final exercises = <WorkoutRoutineExercise>[];
    for (final draft in _drafts.values) {
      final sets = int.tryParse(draft.sets.text) ?? 0;
      final reps = int.tryParse(draft.reps.text) ?? 0;
      final weight = double.tryParse(draft.weight.text) ?? 0;
      if (sets <= 0 || reps <= 0 || weight < 0) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('请检查每个动作的组数、次数和重量。')));
        return;
      }
      exercises.add(
        WorkoutRoutineExercise(
          exerciseSnapshot: draft.exercise,
          defaultSets: sets,
          defaultReps: reps,
          defaultWeight: weight,
        ),
      );
    }
    Navigator.of(context).pop(exercises);
  }

  @override
  Widget build(BuildContext context) {
    final allFiltered = _filteredExercises;
    final bodyParts =
        widget.availableExercises
            .map((exercise) => exercise.bodyPart?.trim().toLowerCase())
            .whereType<String>()
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final equipment =
        widget.availableExercises
            .map((exercise) => exercise.equipment?.trim().toLowerCase())
            .whereType<String>()
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    return Scaffold(
      appBar: AppBar(title: const Text('直接添加动作')),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            sliver: SliverToBoxAdapter(
              child: _SetupSectionHeader(
                title: '本次训练',
                subtitle: _drafts.isEmpty
                    ? '先从动作库或全部动作中选择动作。'
                    : '已添加 ${_drafts.length} 个动作，可调整组数、次数和重量。',
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            sliver: SliverToBoxAdapter(
              child: _drafts.isEmpty
                  ? const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('暂未添加动作'),
                      ),
                    )
                  : Column(
                      children: [
                        for (final draft in _drafts.values)
                          _DraftExerciseCard(
                            draft: draft,
                            onRemove: () => _toggleExercise(draft.exercise),
                          ),
                      ],
                    ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            sliver: SliverToBoxAdapter(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('动作库'),
                  subtitle: Text(
                    _libraryExercises.isEmpty
                        ? '完成训练后，动作会出现在这里。'
                        : '${_libraryExercises.length} 个过去使用过的动作',
                  ),
                  trailing: Icon(
                    _showLibraryExercises
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                  onTap: () => setState(
                    () => _showLibraryExercises = !_showLibraryExercises,
                  ),
                ),
              ),
            ),
          ),
          if (_showLibraryExercises && _libraryExercises.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              sliver: SliverToBoxAdapter(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('动作库暂为空，请从“全部动作”中添加。'),
                  ),
                ),
              ),
            )
          else if (_showLibraryExercises)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              sliver: SliverList.builder(
                itemCount: _libraryExercises.length,
                itemBuilder: (context, index) {
                  final exercise = _libraryExercises[index];
                  return _ExercisePickerTile(
                    exercise: exercise,
                    selected: _drafts.containsKey(exercise.id),
                    onPressed: () => _toggleExercise(exercise),
                    onRemove: widget.onRemoveLibraryExercise == null
                        ? null
                        : () => _confirmRemoveLibraryExercise(exercise),
                  );
                },
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            sliver: SliverToBoxAdapter(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: const Icon(Icons.menu_book_rounded),
                  title: const Text('全部动作'),
                  subtitle: Text(
                    _showAllExercises
                        ? '搜索、筛选并从完整动作目录中添加'
                        : '从 ${widget.availableExercises.length} 个动作中选择',
                  ),
                  trailing: Icon(
                    _showAllExercises
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                  onTap: () =>
                      setState(() => _showAllExercises = !_showAllExercises),
                ),
              ),
            ),
          ),
          if (_showAllExercises) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              sliver: SliverToBoxAdapter(
                child: TextField(
                  controller: _query,
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: '搜索动作、器械或肌群',
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _bodyPart,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: '部位'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('全部部位'),
                          ),
                          ...bodyParts.map(
                            (value) => DropdownMenuItem<String?>(
                              value: value,
                              child: Text(localizedBodyPartName(value)),
                            ),
                          ),
                        ],
                        onChanged: (value) => setState(() => _bodyPart = value),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _equipment,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: '器械'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('全部器械'),
                          ),
                          ...equipment.map(
                            (value) => DropdownMenuItem<String?>(
                              value: value,
                              child: Text(localizedEquipment(value)),
                            ),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _equipment = value),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '匹配 ${allFiltered.length} 个动作',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (_bodyPart != null ||
                        _equipment != null ||
                        _search.isNotEmpty)
                      TextButton(
                        onPressed: _clearAllFilters,
                        child: const Text('清除筛选'),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
              sliver: SliverList.builder(
                itemCount: allFiltered.length,
                itemBuilder: (context, index) => _ExercisePickerTile(
                  exercise: allFiltered[index],
                  selected: _drafts.containsKey(allFiltered[index].id),
                  onPressed: () => _toggleExercise(allFiltered[index]),
                ),
              ),
            ),
          ] else
            const SliverPadding(
              padding: EdgeInsets.only(bottom: 120),
              sliver: SliverToBoxAdapter(child: SizedBox.shrink()),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(_drafts.isEmpty ? '开始训练' : '开始训练（${_drafts.length} 个动作）'),
        ),
      ),
    );
  }
}

class _SetupSectionHeader extends StatelessWidget {
  const _SetupSectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 2),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _ExercisePickerTile extends StatelessWidget {
  const _ExercisePickerTile({
    required this.exercise,
    required this.selected,
    required this.onPressed,
    this.onRemove,
  });

  final ExerciseTemplate exercise;
  final bool selected;
  final VoidCallback onPressed;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      leading: SizedBox.square(
        dimension: 52,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExerciseMediaThumbnail(exercise: exercise),
            if (selected)
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.42),
                child: const Icon(Icons.check_rounded, color: Colors.white),
              ),
          ],
        ),
      ),
      title: Text(localizedExerciseName(exercise.name)),
      subtitle: Text(
        '${localizedEquipment(exercise.equipment)} · ${localizedMuscleNames(exercise.targetMuscleIds)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onRemove != null)
            IconButton(
              tooltip: '删除动作库记录',
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          IconButton(
            tooltip: selected ? '移除动作' : '添加动作',
            onPressed: onPressed,
            icon: Icon(
              selected
                  ? Icons.remove_circle_outline_rounded
                  : Icons.add_circle_outline_rounded,
            ),
          ),
        ],
      ),
      onTap: onPressed,
    ),
  );
}

class _WorkoutDraft {
  _WorkoutDraft(this.exercise)
    : sets = TextEditingController(text: '${exercise.defaultSets}'),
      reps = TextEditingController(text: '${exercise.defaultReps}'),
      weight = TextEditingController();

  final ExerciseTemplate exercise;
  final TextEditingController sets;
  final TextEditingController reps;
  final TextEditingController weight;

  void dispose() {
    sets.dispose();
    reps.dispose();
    weight.dispose();
  }
}

class _DraftExerciseCard extends StatelessWidget {
  const _DraftExerciseCard({required this.draft, required this.onRemove});

  final _WorkoutDraft draft;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  localizedExerciseName(draft.exercise.name),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: '移除动作',
                onPressed: onRemove,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: draft.sets,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '组数',
                    suffixText: '组',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: draft.reps,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '次数',
                    suffixText: '次',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: draft.weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: '起始重量',
                    suffixText: 'kg',
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
