// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/exercise_template.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../heatmap/domain/muscle_region.dart';
import '../../heatmap/presentation/widgets/muscle_heatmap.dart';
import '../data/exercise_catalog.dart';
import '../data/exercise_dataset_loader.dart';
import 'exercise_detail_sheet.dart';
import 'exercise_localization.dart';
import 'exercise_media_stage.dart';

class _EquipmentFilterOption {
  const _EquipmentFilterOption({required this.label, required this.equipment});

  final String label;
  final String? equipment;
}

const List<_EquipmentFilterOption> _equipmentFilterOptions = [
  _EquipmentFilterOption(label: '全部器械', equipment: null),
  _EquipmentFilterOption(label: '龙门架/绳索', equipment: 'cable'),
  _EquipmentFilterOption(label: '杠杆器械', equipment: 'leverage machine'),
  _EquipmentFilterOption(label: '史密斯机', equipment: 'smith machine'),
  _EquipmentFilterOption(label: '杠铃', equipment: 'barbell'),
  _EquipmentFilterOption(label: '哑铃', equipment: 'dumbbell'),
  _EquipmentFilterOption(label: '徒手', equipment: 'body weight'),
  _EquipmentFilterOption(label: '壶铃', equipment: 'kettlebell'),
  _EquipmentFilterOption(label: '雪橇/蹬腿机', equipment: 'sled machine'),
];

const List<String> _customMuscleOptions = [
  'pectorals',
  'lats',
  'deltoids',
  'biceps',
  'triceps',
  'abs',
  'obliques',
  'quadriceps',
  'hamstrings',
  'glutes',
  'calves',
  'trapezius',
  'lower_back',
  'forearms',
];

class ExerciseExplorerPage extends ConsumerStatefulWidget {
  const ExerciseExplorerPage({
    super.key,
    this.initialMuscleFilter,
    this.onMuscleFilterChanged,
    this.showAppBar = true,
    this.onPickExercise,
  });

  final String? initialMuscleFilter;
  final ValueChanged<String?>? onMuscleFilterChanged;
  final bool showAppBar;
  final ValueChanged<ExerciseTemplate>? onPickExercise;

  @override
  ConsumerState<ExerciseExplorerPage> createState() =>
      _ExerciseExplorerPageState();
}

class _ExerciseExplorerPageState extends ConsumerState<ExerciseExplorerPage> {
  static const _uuid = Uuid();

  String _query = '';
  String? _bodyPart;
  String? _equipmentFilter;
  String? _muscleFilter;
  bool _showMuscleMap = false;
  MuscleView _heatmapView = MuscleView.front;

  @override
  void initState() {
    super.initState();
    _muscleFilter = _normalizeMuscle(widget.initialMuscleFilter);
    _syncHeatmapViewForMuscle(_muscleFilter);
  }

  @override
  void didUpdateWidget(covariant ExerciseExplorerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialMuscleFilter != widget.initialMuscleFilter) {
      setState(() {
        _muscleFilter = _normalizeMuscle(widget.initialMuscleFilter);
        _syncHeatmapViewForMuscle(_muscleFilter);
      });
    }
  }

  void _syncHeatmapViewForMuscle(String? muscleGroupId) {
    if (muscleGroupId == null) return;
    final region = muscleRegions
        .where((r) => r.groupId == muscleGroupId)
        .firstOrNull;
    if (region != null) {
      _heatmapView = region.view;
    }
  }

  static String? _normalizeMuscle(String? raw) {
    final trimmed = raw?.trim().toLowerCase();
    if (trimmed == null || trimmed.isEmpty) return null;
    return exerciseMuscleAliases[trimmed] ?? trimmed;
  }

  void _setMuscleFilter(String? next) {
    final normalized = _normalizeMuscle(next);
    if (_muscleFilter == normalized) return;
    setState(() {
      _muscleFilter = normalized;
      _syncHeatmapViewForMuscle(normalized);
    });
    widget.onMuscleFilterChanged?.call(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final datasetState = ref.watch(exerciseDatasetProvider);
    final saved =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;

    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: const Text('动作探索')) : null,
      floatingActionButton: FloatingActionButton(
        tooltip: '新建自定义动作',
        onPressed: () => _openCreateExerciseDialog(context),
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        child: datasetState.when(
          data: (dataset) => _buildCatalog(
            context,
            dataset: dataset,
            saved: saved,
            pinnedIds: settings.pinnedExerciseIds.toSet(),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('动作库加载失败'),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => ref.invalidate(exerciseDatasetProvider),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCatalog(
    BuildContext context, {
    required List<ExerciseTemplate> dataset,
    required List<ExerciseTemplate> saved,
    required Set<String> pinnedIds,
  }) {
    final colors = AppColors.of(context);
    final byId = <String, ExerciseTemplate>{
      for (final exercise in dataset) exercise.id: exercise,
      for (final exercise in saved) exercise.id: exercise,
    };
    final exercises = byId.values.toList()
      ..sort((a, b) {
        final aPinned = pinnedIds.contains(a.id);
        final bPinned = pinnedIds.contains(b.id);
        if (aPinned != bPinned) return aPinned ? -1 : 1;
        return localizedExerciseName(a.name)
            .compareTo(localizedExerciseName(b.name));
      });

    final bodyParts =
        exercises
            .map((exercise) => exercise.bodyPart?.trim().toLowerCase())
            .whereType<String>()
            .where((part) => part.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final selectedBodyPart = bodyParts.contains(_bodyPart) ? _bodyPart : null;
    final query = _query.trim().toLowerCase();

    final filtered = exercises
        .where((exercise) {
          final part = exercise.bodyPart?.trim().toLowerCase();
          if (selectedBodyPart != null && part != selectedBodyPart) {
            return false;
          }
          if (!_matchesEquipment(exercise.equipment, _equipmentFilter)) {
            return false;
          }
          if (!_matchesMuscle(exercise, _muscleFilter)) {
            return false;
          }
          if (query.isEmpty) {
            return true;
          }
          final searchText = [
            localizedExerciseSearchText(exercise.name),
            exercise.name.toLowerCase(),
            if (part != null) localizedBodyPartName(part),
            ?part,
            localizedEquipment(exercise.equipment),
            exercise.equipment?.toLowerCase() ?? '',
            localizedMuscleNames(exercise.targetMuscleIds),
            exercise.targetMuscleIds.join(' '),
          ].join(' ').toLowerCase();
          return searchText.contains(query);
        })
        .toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: '搜索动作名称或部位',
              filled: true,
              fillColor: colors.cardSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.cardBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.cardBorder),
              ),
              isDense: true,
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _equipmentFilterOptions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final option = _equipmentFilterOptions[index];
              final selected = _equipmentFilter == option.equipment;
              return FilterChip(
                label: Text(option.label),
                selected: selected,
                selectedColor: colors.accent.withValues(alpha: 0.18),
                checkmarkColor: colors.accent,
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
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: selectedBodyPart,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: '训练部位',
                    filled: true,
                    fillColor: colors.cardSurface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('全部部位'),
                    ),
                    ...bodyParts.map(
                      (part) => DropdownMenuItem<String?>(
                        value: part,
                        child: Text(localizedBodyPartName(part)),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _bodyPart = value),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                avatar: Icon(
                  Icons.accessibility_new_rounded,
                  size: 16,
                  color: _showMuscleMap ? colors.accent : colors.textSecondary,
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
            ],
          ),
        ),
        if (_showMuscleMap)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: GlassCard(
              padding: const EdgeInsets.all(10),
              borderRadius: BorderRadius.circular(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text('点击肌群过滤动作', style: AppTypography.caption),
                      const Spacer(),
                      SegmentedButton<MuscleView>(
                        segments: const [
                          ButtonSegment(
                            value: MuscleView.front,
                            label: Text('正面'),
                          ),
                          ButtonSegment(
                            value: MuscleView.back,
                            label: Text('背面'),
                          ),
                        ],
                        selected: <MuscleView>{_heatmapView},
                        onSelectionChanged: (selection) {
                          setState(() => _heatmapView = selection.first);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 190,
                    child: Center(
                      child: MuscleHeatmap(
                        scores: _muscleFilter == null
                            ? const <String, double>{}
                            : <String, double>{_muscleFilter!: 1.0},
                        activeView: _heatmapView,
                        selectedRegionId: _muscleFilter,
                        onRegionTap: (region) {
                          HapticFeedback.selectionClick();
                          _setMuscleFilter(
                            _muscleFilter == region.groupId
                                ? null
                                : region.groupId,
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Row(
            children: [
              Text(
                '共 ${filtered.length} 个动作',
                style: AppTypography.caption.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              if (_muscleFilter != null) ...[
                const SizedBox(width: 8),
                InputChip(
                  label: Text(localizedMuscleName(_muscleFilter!)),
                  onDeleted: () => _setMuscleFilter(null),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('没有符合条件的动作'))
              : ListView.builder(
                  itemCount: filtered.length,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 92),
                  itemBuilder: (context, index) {
                    final exercise = filtered[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ExerciseCard(
                        exercise: exercise,
                        isPinned: pinnedIds.contains(exercise.id),
                        onPickExercise: widget.onPickExercise,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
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
    if (_normalizeMuscle(exercise.bodyPart) == muscleFilter) return true;
    return false;
  }

  Future<void> _openCreateExerciseDialog(BuildContext context) async {
    final created = await showDialog<ExerciseTemplate>(
      context: context,
      builder: (dialogContext) => _CreateExerciseDialog(uuid: _uuid),
    );

    if (created != null) {
      await ref.read(exerciseTemplatesProvider.notifier).save(created);
    }
  }
}

class _CreateExerciseDialog extends StatefulWidget {
  const _CreateExerciseDialog({required this.uuid});

  final Uuid uuid;

  @override
  State<_CreateExerciseDialog> createState() => _CreateExerciseDialogState();
}

class _CreateExerciseDialogState extends State<_CreateExerciseDialog> {
  final _nameController = TextEditingController();
  final _stepsController = TextEditingController();
  var _selectedEquipment = 'barbell';
  var _selectedBodyPart = 'chest';
  var _selectedMuscle = 'pectorals';
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    _stepsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('新建自定义动作'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: '动作名称',
                hintText: '例如：上斜史密斯卧推',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedEquipment,
              decoration: const InputDecoration(labelText: '器械'),
              items: equipmentZh.entries
                  .map(
                    (entry) => DropdownMenuItem<String>(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedEquipment = value);
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedBodyPart,
              decoration: const InputDecoration(labelText: '训练部位'),
              items: bodyPartZh.entries
                  .map(
                    (entry) => DropdownMenuItem<String>(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedBodyPart = value);
                }
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedMuscle,
              decoration: const InputDecoration(labelText: '目标肌群'),
              items: _customMuscleOptions
                  .map(
                    (muscle) => DropdownMenuItem<String>(
                      value: muscle,
                      child: Text(localizedMuscleName(muscle)),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedMuscle = value);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _stepsController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '动作要点（每行一步，可选）',
                hintText: '收紧核心，控制下放节奏',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              setState(() => _errorText = '请输入动作名称');
              return;
            }
            final steps = _stepsController.text
                .split('\n')
                .map((line) => line.trim())
                .where((line) => line.isNotEmpty)
                .toList(growable: false);
            final now = DateTime.now().toUtc();
            Navigator.of(context).pop(
              ExerciseTemplate(
                id: 'custom-${widget.uuid.v4()}',
                name: name,
                category: 'strength',
                bodyPart: _selectedBodyPart,
                equipment: _selectedEquipment,
                targetMuscleIds: <String>[_selectedMuscle],
                instructionSteps: steps,
                source: 'custom',
                createdAt: now,
                updatedAt: now,
              ),
            );
          },
          child: const Text('保存动作'),
        ),
      ],
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.isPinned,
    this.onPickExercise,
  });

  final ExerciseTemplate exercise;
  final bool isPinned;
  final ValueChanged<ExerciseTemplate>? onPickExercise;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final equipment = localizedEquipment(exercise.equipment);
    final bodyPart = exercise.bodyPart?.trim().isNotEmpty == true
        ? localizedBodyPartName(exercise.bodyPart!)
        : null;
    final muscles = localizedMuscleNames(exercise.targetMuscleIds);
    final details = [
      ?bodyPart,
      equipment,
      if (muscles.isNotEmpty) muscles,
    ].join(' · ');

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: BorderRadius.circular(22),
      onTap: () => showExerciseDetailSheet(
        context: context,
        exercise: exercise,
        onAddToWorkout: onPickExercise == null
            ? null
            : () => onPickExercise!(exercise),
      ),
      child: Row(
        children: [
          ExerciseMediaStage(exercise: exercise, animate: false, size: 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        localizedExerciseName(exercise.name),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.cardTitle,
                      ),
                    ),
                    if (isPinned) ...[
                      const SizedBox(width: 6),
                      Icon(
                        Icons.push_pin_rounded,
                        size: 16,
                        color: colors.accent,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (onPickExercise != null) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: '选择动作',
              onPressed: () => onPickExercise!(exercise),
              icon: Icon(
                Icons.add_circle_outline_rounded,
                color: colors.accent,
              ),
            ),
          ] else
            Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
        ],
      ),
    );
  }
}
