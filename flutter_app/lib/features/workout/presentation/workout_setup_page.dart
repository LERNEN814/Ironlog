// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_routine_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/presentation/exercise_detail_sheet.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../exercises/presentation/exercise_media_stage.dart';
import '../../heatmap/domain/muscle_region.dart';
import '../../heatmap/presentation/widgets/muscle_heatmap.dart';
import '../application/exercise_ranking.dart';
import '../application/weight_utils.dart';

class _EquipmentOption {
  const _EquipmentOption({required this.label, required this.equipment});

  final String label;
  final String? equipment;
}

const List<_EquipmentOption> _setupEquipmentOptions = <_EquipmentOption>[
  _EquipmentOption(label: '全部器械', equipment: null),
  _EquipmentOption(label: '龙门架/绳索', equipment: 'cable'),
  _EquipmentOption(label: '杠杆器械', equipment: 'leverage machine'),
  _EquipmentOption(label: '史密斯机', equipment: 'smith machine'),
  _EquipmentOption(label: '杠铃', equipment: 'barbell'),
  _EquipmentOption(label: '哑铃', equipment: 'dumbbell'),
  _EquipmentOption(label: '徒手', equipment: 'body weight'),
  _EquipmentOption(label: '壶铃', equipment: 'kettlebell'),
];

/// Lets a user compose a workout or split routine with pinned & high-usage
/// exercises ranked at the top, search, equipment chips, and muscle-map picker.
class WorkoutSetupPage extends ConsumerStatefulWidget {
  const WorkoutSetupPage({
    super.key,
    required this.availableExercises,
    this.libraryExercises = const <ExerciseTemplate>[],
    this.onRemoveLibraryExercise,
    this.initialSelected = const <WorkoutRoutineExercise>[],
    this.initialMuscleFilter,
    this.title = '直接添加动作',
    this.confirmLabelBuilder,
  });

  final List<ExerciseTemplate> availableExercises;
  final List<ExerciseTemplate> libraryExercises;
  final Future<void> Function(ExerciseTemplate exercise)?
  onRemoveLibraryExercise;
  final List<WorkoutRoutineExercise> initialSelected;
  final String? initialMuscleFilter;
  final String title;
  final String Function(int count)? confirmLabelBuilder;

  @override
  ConsumerState<WorkoutSetupPage> createState() => _WorkoutSetupPageState();
}

class _WorkoutSetupPageState extends ConsumerState<WorkoutSetupPage> {
  final TextEditingController _query = TextEditingController();
  final Map<String, _WorkoutDraft> _drafts = <String, _WorkoutDraft>{};
  final Set<String> _removedLibraryIds = <String>{};

  String _search = '';
  String? _bodyPart;
  String? _equipmentFilter;
  String? _muscleFilter;
  bool _showMuscleMap = false;
  MuscleView _heatmapView = MuscleView.front;
  bool _showAllExercises = false;
  bool _showLibraryExercises = false;
  WeightUnit? _seededUnit;

  @override
  void initState() {
    super.initState();
    _muscleFilter = _normalizeMuscle(widget.initialMuscleFilter);
    _syncHeatmapView(_muscleFilter);
    final unit =
        ref.read(appSettingsProvider).valueOrNull?.weightUnit ?? WeightUnit.kg;
    _seededUnit = unit;
    for (final item in widget.initialSelected) {
      _drafts[item.exerciseSnapshot.id] = _WorkoutDraft(
        item.exerciseSnapshot,
        sets: item.defaultSets,
        reps: item.defaultReps,
        weightKg: item.defaultWeight,
        unit: unit,
      );
    }
  }

  @override
  void dispose() {
    _query.dispose();
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  static String? _normalizeMuscle(String? raw) {
    final trimmed = raw?.trim().toLowerCase();
    if (trimmed == null || trimmed.isEmpty) return null;
    return exerciseMuscleAliases[trimmed] ?? trimmed;
  }

  void _syncHeatmapView(String? muscleGroupId) {
    if (muscleGroupId == null) return;
    final region = muscleRegions
        .where((r) => r.groupId == muscleGroupId)
        .firstOrNull;
    if (region != null) {
      _heatmapView = region.view;
    }
  }

  bool get _hasActiveFilter =>
      _search.trim().isNotEmpty ||
      _bodyPart != null ||
      _equipmentFilter != null ||
      _muscleFilter != null;

  List<ExerciseTemplate> get _libraryExercises {
    final byId = <String, ExerciseTemplate>{};
    for (final exercise in widget.libraryExercises) {
      if (_removedLibraryIds.contains(exercise.id)) continue;
      byId[exercise.id] = exercise;
    }
    return byId.values.toList(growable: false);
  }

  bool _matchesEquipment(String? rawEquipment, String? filter) {
    if (filter == null) return true;
    final normalized = rawEquipment?.trim().toLowerCase() ?? 'body weight';
    if (filter == 'cable') {
      return normalized == 'cable' || normalized == 'rope';
    }
    return normalized == filter;
  }

  bool _matchesMuscle(ExerciseTemplate exercise, String? muscleFilter) {
    if (muscleFilter == null) return true;
    for (final raw in exercise.targetMuscleIds) {
      if (_normalizeMuscle(raw) == muscleFilter) return true;
    }
    return _normalizeMuscle(exercise.bodyPart) == muscleFilter;
  }

  List<ExerciseTemplate> _filterExercises(Iterable<ExerciseTemplate> source) {
    final query = _search.trim().toLowerCase();
    return source
        .where((exercise) {
          final part = exercise.bodyPart?.trim().toLowerCase();
          if (_bodyPart != null && part != _bodyPart) return false;
          if (!_matchesEquipment(exercise.equipment, _equipmentFilter)) {
            return false;
          }
          if (!_matchesMuscle(exercise, _muscleFilter)) return false;
          if (query.isEmpty) return true;
          final searchable = [
            localizedExerciseSearchText(exercise.name),
            exercise.name.toLowerCase(),
            if (part != null) localizedBodyPartName(part),
            ?part,
            localizedEquipment(exercise.equipment),
            exercise.equipment?.toLowerCase() ?? '',
            localizedMuscleNames(exercise.targetMuscleIds),
            exercise.targetMuscleIds.join(' '),
          ].join(' ').toLowerCase();
          return searchable.contains(query);
        })
        .toList(growable: false);
  }

  void _toggleExercise(ExerciseTemplate exercise, WeightUnit unit) {
    HapticFeedback.selectionClick();
    setState(() {
      final existing = _drafts.remove(exercise.id);
      if (existing != null) {
        existing.dispose();
      } else {
        _drafts[exercise.id] = _WorkoutDraft(exercise, unit: unit);
      }
    });
  }

  void _clearAllFilters() {
    setState(() {
      _bodyPart = null;
      _equipmentFilter = null;
      _muscleFilter = null;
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

  void _start(WeightUnit weightUnit) {
    if (_drafts.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('至少添加一个动作后才能开始训练。')));
      return;
    }
    final exercises = <WorkoutRoutineExercise>[];
    for (final draft in _drafts.values) {
      final sets = int.tryParse(draft.sets.text.trim()) ?? 0;
      final reps = int.tryParse(draft.reps.text.trim()) ?? 0;
      final rawWeight = draft.weight.text.trim();
      final enteredWeight = rawWeight.isEmpty
          ? 0.0
          : (double.tryParse(rawWeight) ?? -1.0);
      if (sets <= 0 || reps <= 0 || enteredWeight < 0) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('请检查每个动作的组数、次数和重量。')));
        return;
      }
      exercises.add(
        WorkoutRoutineExercise(
          exerciseSnapshot: draft.exercise,
          defaultSets: sets,
          defaultReps: reps,
          defaultWeight: displayWeightToKg(enteredWeight, weightUnit),
        ),
      );
    }
    Navigator.of(context).pop(exercises);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppSettings>>(appSettingsProvider, (previous, next) {
      final nextUnit = next.valueOrNull?.weightUnit;
      if (nextUnit == null || _seededUnit == null || _seededUnit == nextUnit) {
        return;
      }
      for (final draft in _drafts.values) {
        draft.convertDisplayUnit(from: _seededUnit!, to: nextUnit);
      }
      _seededUnit = nextUnit;
    });

    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];

    final weightUnit = settings.weightUnit;

    final pinnedIds = settings.pinnedExerciseIds.toSet();
    final usageStats = computeExerciseUsageStats(sessions);

    final mergedMap = <String, ExerciseTemplate>{
      for (final e in widget.availableExercises) e.id: e,
      for (final e in _libraryExercises) e.id: e,
    };
    final rankedAll = rankExercisesForSelection(
      exercises: mergedMap.values,
      pinnedIds: pinnedIds,
      stats: usageStats,
    );
    final rankedLibrary = rankExercisesForSelection(
      exercises: _libraryExercises,
      pinnedIds: pinnedIds,
      stats: usageStats,
    );
    final frequentAndPinned = rankedAll
        .where(
          (e) =>
              pinnedIds.contains(e.id) ||
              (usageStats[e.id]?.usageCount ?? 0) > 0,
        )
        .toList(growable: false);

    final filtered = _filterExercises(rankedAll);
    final bodyParts =
        rankedAll
            .map((exercise) => exercise.bodyPart?.trim().toLowerCase())
            .whereType<String>()
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final selectedBodyPart = bodyParts.contains(_bodyPart) ? _bodyPart : null;

    final confirmText =
        widget.confirmLabelBuilder?.call(_drafts.length) ??
        (_drafts.isEmpty ? '开始训练' : '开始训练（${_drafts.length} 个动作）');

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            sliver: SliverToBoxAdapter(
              child: _SetupSectionHeader(
                title: '本次训练',
                subtitle: _drafts.isEmpty
                    ? '先从常用与置顶动作或全部动作中选择动作。'
                    : '已添加 ${_drafts.length} 个动作，可调整组数、次数和重量。',
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            sliver: SliverToBoxAdapter(
              child: _drafts.isEmpty
                  ? GlassCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      child: Text(
                        '暂未添加动作',
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (final draft in _drafts.values)
                          _DraftExerciseCard(
                            draft: draft,
                            weightUnit: weightUnit,
                            onRemove: () =>
                                _toggleExercise(draft.exercise, weightUnit),
                          ),
                      ],
                    ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
            sliver: SliverToBoxAdapter(
              child: TextField(
                controller: _query,
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: '搜索动作、器械或肌群',
                  filled: true,
                  fillColor: colors.cardSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.cardBorder),
                  ),
                  isDense: true,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _setupEquipmentOptions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final option = _setupEquipmentOptions[index];
                  final selected = _equipmentFilter == option.equipment;
                  return FilterChip(
                    label: Text(option.label),
                    selected: selected,
                    selectedColor: colors.accent.withValues(alpha: 0.18),
                    checkmarkColor: colors.accent,
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(
                      color: selected ? colors.accent : colors.cardBorder,
                    ),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _equipmentFilter = option.equipment);
                    },
                  );
                },
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
            sliver: SliverToBoxAdapter(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    avatar: Icon(
                      Icons.accessibility_new_rounded,
                      size: 16,
                      color: _showMuscleMap
                          ? colors.accent
                          : colors.textSecondary,
                    ),
                    label: const Text('按肌肉图筛选'),
                    selected: _showMuscleMap,
                    selectedColor: colors.accent.withValues(alpha: 0.18),
                    checkmarkColor: colors.accent,
                    onSelected: (value) {
                      HapticFeedback.selectionClick();
                      setState(() => _showMuscleMap = value);
                    },
                  ),
                  if (_muscleFilter != null)
                    InputChip(
                      label: Text(localizedMuscleName(_muscleFilter!)),
                      onDeleted: () => setState(() => _muscleFilter = null),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (_hasActiveFilter)
                    TextButton(
                      onPressed: _clearAllFilters,
                      child: const Text('清除筛选'),
                    ),
                ],
              ),
            ),
          ),
          if (_showMuscleMap)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              sliver: SliverToBoxAdapter(
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  borderRadius: BorderRadius.circular(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text('点击正面或背面肌群筛选动作', style: AppTypography.caption),
                          const Spacer(),
                          if (_muscleFilter != null)
                            InputChip(
                              label: Text(localizedMuscleName(_muscleFilter!)),
                              onDeleted: () =>
                                  setState(() => _muscleFilter = null),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 235),
                        child: Builder(
                          builder: (context) {
                            final setupSettings =
                                ref.watch(appSettingsProvider).valueOrNull ??
                                AppSettings.defaults;
                            return MuscleHeatmap(
                              scores: const <String, double>{},
                              pickerMode: true,
                              bodyArtSex: setupSettings.bodyArtSex,
                              tone: setupSettings.heatmapTone,
                              activeView: _heatmapView,
                              selectedRegionId: _muscleFilter,
                              onRegionTap: (region) {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _heatmapView = region.view;
                                  _muscleFilter =
                                      _muscleFilter == region.groupId
                                      ? null
                                      : region.groupId;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_hasActiveFilter) ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              sliver: SliverToBoxAdapter(
                child: Text(
                  '匹配 ${filtered.length} 个动作',
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
            if (filtered.isEmpty)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 120),
                sliver: SliverToBoxAdapter(
                  child: Center(child: Text('没有符合筛选条件的动作')),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                sliver: SliverList.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final exercise = filtered[index];
                    return _ExercisePickerTile(
                      exercise: exercise,
                      selected: _drafts.containsKey(exercise.id),
                      isPinned: pinnedIds.contains(exercise.id),
                      usageCount: usageStats[exercise.id]?.usageCount ?? 0,
                      onPressed: () => _toggleExercise(exercise, weightUnit),
                      onOpenDetail: () => showExerciseDetailSheet(
                        context: context,
                        exercise: exercise,
                        onAddToWorkout: () {
                          if (!_drafts.containsKey(exercise.id)) {
                            _toggleExercise(exercise, weightUnit);
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
          ] else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              sliver: SliverToBoxAdapter(
                child: _SetupSectionHeader(
                  title: '常用与置顶动作',
                  subtitle: frequentAndPinned.isEmpty
                      ? '完成训练或置顶动作后，将自动排在拇指第一屏。'
                      : '按置顶与使用频率排序（共 ${frequentAndPinned.length} 个）',
                ),
              ),
            ),
            if (frequentAndPinned.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                sliver: SliverList.builder(
                  itemCount: frequentAndPinned.length,
                  itemBuilder: (context, index) {
                    final exercise = frequentAndPinned[index];
                    return _ExercisePickerTile(
                      exercise: exercise,
                      selected: _drafts.containsKey(exercise.id),
                      isPinned: pinnedIds.contains(exercise.id),
                      usageCount: usageStats[exercise.id]?.usageCount ?? 0,
                      onPressed: () => _toggleExercise(exercise, weightUnit),
                      onOpenDetail: () => showExerciseDetailSheet(
                        context: context,
                        exercise: exercise,
                        onAddToWorkout: () {
                          if (!_drafts.containsKey(exercise.id)) {
                            _toggleExercise(exercise, weightUnit);
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              sliver: SliverToBoxAdapter(
                child: GlassCard(
                  padding: EdgeInsets.zero,
                  borderRadius: BorderRadius.circular(20),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      leading: const Icon(Icons.history_rounded),
                      title: const Text('动作库'),
                      subtitle: Text(
                        rankedLibrary.isEmpty
                            ? '完成训练后，动作会出现在这里。'
                            : '${rankedLibrary.length} 个过去使用过的动作',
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
            ),
            if (_showLibraryExercises && rankedLibrary.isEmpty)
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                sliver: SliverToBoxAdapter(
                  child: GlassCard(
                    padding: EdgeInsets.all(16),
                    child: Text('动作库暂为空，请从“全部动作”中添加。'),
                  ),
                ),
              )
            else if (_showLibraryExercises)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                sliver: SliverList.builder(
                  itemCount: rankedLibrary.length,
                  itemBuilder: (context, index) {
                    final exercise = rankedLibrary[index];
                    return _ExercisePickerTile(
                      exercise: exercise,
                      selected: _drafts.containsKey(exercise.id),
                      isPinned: pinnedIds.contains(exercise.id),
                      usageCount: usageStats[exercise.id]?.usageCount ?? 0,
                      onPressed: () => _toggleExercise(exercise, weightUnit),
                      onRemove: widget.onRemoveLibraryExercise == null
                          ? null
                          : () => _confirmRemoveLibraryExercise(exercise),
                    );
                  },
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              sliver: SliverToBoxAdapter(
                child: GlassCard(
                  padding: EdgeInsets.zero,
                  borderRadius: BorderRadius.circular(20),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      leading: const Icon(Icons.menu_book_rounded),
                      title: const Text('全部动作'),
                      subtitle: Text(
                        _showAllExercises
                            ? '浏览并筛选完整动作目录'
                            : '从 ${widget.availableExercises.length} 个动作中选择',
                      ),
                      trailing: Icon(
                        _showAllExercises
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                      ),
                      onTap: () => setState(
                        () => _showAllExercises = !_showAllExercises,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_showAllExercises) ...[
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                sliver: SliverToBoxAdapter(
                  child: DropdownButtonFormField<String?>(
                    initialValue: selectedBodyPart,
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
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                sliver: SliverList.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final exercise = filtered[index];
                    return _ExercisePickerTile(
                      exercise: exercise,
                      selected: _drafts.containsKey(exercise.id),
                      isPinned: pinnedIds.contains(exercise.id),
                      usageCount: usageStats[exercise.id]?.usageCount ?? 0,
                      onPressed: () => _toggleExercise(exercise, weightUnit),
                      onOpenDetail: () => showExerciseDetailSheet(
                        context: context,
                        exercise: exercise,
                        onAddToWorkout: () {
                          if (!_drafts.containsKey(exercise.id)) {
                            _toggleExercise(exercise, weightUnit);
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
            ] else
              const SliverPadding(
                padding: EdgeInsets.only(bottom: 120),
                sliver: SliverToBoxAdapter(child: SizedBox.shrink()),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: () => _start(weightUnit),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(confirmText),
          style: FilledButton.styleFrom(
            backgroundColor: colors.accent,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
          ),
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
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.sectionTitle),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppTypography.caption.copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }
}

class _ExercisePickerTile extends StatelessWidget {
  const _ExercisePickerTile({
    required this.exercise,
    required this.selected,
    required this.isPinned,
    required this.usageCount,
    required this.onPressed,
    this.onOpenDetail,
    this.onRemove,
  });

  final ExerciseTemplate exercise;
  final bool selected;
  final bool isPinned;
  final int usageCount;
  final VoidCallback onPressed;
  final VoidCallback? onOpenDetail;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final subtitleParts = <String>[
      localizedEquipment(exercise.equipment),
      if (exercise.targetMuscleIds.isNotEmpty)
        localizedMuscleNames(exercise.targetMuscleIds),
      if (usageCount > 0) '已练 $usageCount 次',
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        borderRadius: BorderRadius.circular(18),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        onTap: onPressed,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 52,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ExerciseMediaStage(
                    exercise: exercise,
                    animate: false,
                    size: 52,
                  ),
                  if (selected)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: ColoredBox(
                        color: colors.accent.withValues(alpha: 0.48),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          localizedExerciseName(exercise.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyStrong,
                        ),
                      ),
                      if (isPinned) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.push_pin_rounded,
                          size: 14,
                          color: colors.accent,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (onOpenDetail != null)
              IconButton(
                tooltip: '动作演示',
                onPressed: onOpenDetail,
                icon: Icon(
                  Icons.play_circle_outline_rounded,
                  color: colors.textSecondary,
                ),
              ),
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
                color: selected ? colors.accent : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutDraft {
  _WorkoutDraft(
    this.exercise, {
    int? sets,
    int? reps,
    double weightKg = 0,
    WeightUnit unit = WeightUnit.kg,
  }) : sets = TextEditingController(text: '${sets ?? exercise.defaultSets}'),
       reps = TextEditingController(text: '${reps ?? exercise.defaultReps}'),
       weight = TextEditingController(
         text: formatEditableWeight(weightKg, unit),
       );

  final ExerciseTemplate exercise;
  final TextEditingController sets;
  final TextEditingController reps;
  final TextEditingController weight;

  void convertDisplayUnit({required WeightUnit from, required WeightUnit to}) {
    final trimmed = weight.text.trim();
    if (trimmed.isEmpty) return;
    final parsed = double.tryParse(trimmed);
    if (parsed == null || parsed <= 0) return;
    final kg = displayWeightToKg(parsed, from);
    weight.text = formatEditableWeight(kg, to);
  }

  void dispose() {
    sets.dispose();
    reps.dispose();
    weight.dispose();
  }
}

class _DraftExerciseCard extends StatelessWidget {
  const _DraftExerciseCard({
    required this.draft,
    required this.weightUnit,
    required this.onRemove,
  });

  final _WorkoutDraft draft;
  final WeightUnit weightUnit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        borderRadius: BorderRadius.circular(18),
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    localizedExerciseName(draft.exercise.name),
                    style: AppTypography.cardTitle,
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
                    style: AppTypography.tabularNumbers(AppTypography.body),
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
                    style: AppTypography.tabularNumbers(AppTypography.body),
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
                    style: AppTypography.tabularNumbers(AppTypography.body),
                    decoration: InputDecoration(
                      labelText: '起始重量',
                      suffixText: weightUnit.name,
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
}
