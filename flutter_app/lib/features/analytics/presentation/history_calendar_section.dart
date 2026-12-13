import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../heatmap/presentation/gymmane/calendar_heatmap.dart';
import '../../heatmap/presentation/gymmane/heat_norm.dart';
import '../../workout/application/weight_utils.dart';
import '../../workout/presentation/routine_name_dialog.dart';
import '../../workout/presentation/workout_launcher.dart';
import '../domain/workout_history_filter.dart';

/// Calendar grid, multi-axis filter panel, and swipe-deletable workout history
/// cards with sleep/energy badges and detail/edit modal sheet.
class HistoryCalendarSection extends ConsumerStatefulWidget {
  const HistoryCalendarSection({super.key});

  @override
  ConsumerState<HistoryCalendarSection> createState() =>
      _HistoryCalendarSectionState();
}

class _HistoryCalendarSectionState
    extends ConsumerState<HistoryCalendarSection> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selectedDay;
  DateTimeRange? _dateRange;
  String? _actionFilter;
  String? _muscleFilter;
  final Set<String> _dismissedSessionIds = <String>{};

  void _changeMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  void _clearFilters() {
    setState(() {
      _selectedDay = null;
      _dateRange = null;
      _actionFilter = null;
      _muscleFilter = null;
    });
  }

  void _dismissSession(String id) {
    if (mounted) {
      setState(() => _dismissedSessionIds.add(id));
    }
    unawaited(_deleteSession(id));
  }

  Future<void> _deleteSession(String id) async {
    try {
      await ref.read(workoutSessionsProvider.notifier).delete(id);
    } on Object {
      if (!mounted) return;
      setState(() => _dismissedSessionIds.remove(id));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('删除训练记录失败，请重试。')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final sessionsState = ref.watch(workoutSessionsProvider);
    final sessions = sessionsState.valueOrNull ?? const <WorkoutSession>[];
    final datasetState = ref.watch(exerciseDatasetProvider);
    final dataset = datasetState.valueOrNull ?? const <ExerciseTemplate>[];
    final savedTemplates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];

    final exercisesById = <String, ExerciseTemplate>{
      for (final exercise in dataset) exercise.id: exercise,
      for (final exercise in savedTemplates) exercise.id: exercise,
    };

    final visibleSessions = sessions
        .where((session) => !_dismissedSessionIds.contains(session.id))
        .toList(growable: false);

    final referencedIds = <String>{
      for (final session in visibleSessions)
        for (final set in session.sets)
          if (set.exerciseId.trim().isNotEmpty) set.exerciseId,
    };
    final filterTemplates = uniqueExerciseTemplatesById(<ExerciseTemplate>[
      ...savedTemplates,
      for (final id in referencedIds)
        if (exercisesById.containsKey(id)) exercisesById[id]!,
    ]);
    final orderedTemplates = orderExerciseTemplates(
      filterTemplates,
      settings.templateOrder,
    );

    final activeActionFilter =
        orderedTemplates.any((t) => t.id == _actionFilter)
        ? _actionFilter
        : null;
    final muscles = uniqueNonEmptyIds(
      filterTemplates.expand((t) => t.targetMuscleIds),
    )..sort();
    final activeMuscleFilter = muscles.contains(_muscleFilter)
        ? _muscleFilter
        : null;

    var filtered = filterWorkoutSessions(
      sessions: visibleSessions,
      templates: filterTemplates,
      dateRange: _dateRange,
      actionId: activeActionFilter,
      muscleId: activeMuscleFilter,
    );

    final selectedDay = _selectedDay;
    if (selectedDay != null) {
      filtered = filtered
          .where((session) {
            final local = session.startedAt.toLocal();
            return local.year == selectedDay.year &&
                local.month == selectedDay.month &&
                local.day == selectedDay.day;
          })
          .toList(growable: false);
    }
    final sorted = [...filtered]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    final hasFilters =
        _selectedDay != null ||
        _dateRange != null ||
        activeActionFilter != null ||
        activeMuscleFilter != null;

    final sessionsByDay = <DateTime, List<WorkoutSession>>{};
    DateTime? latestSessionMonth;
    for (final session in visibleSessions) {
      final local = session.startedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      sessionsByDay.putIfAbsent(day, () => []).add(session);
      final m = DateTime(local.year, local.month);
      if (latestSessionMonth == null || m.isAfter(latestSessionMonth)) {
        latestSessionMonth = m;
      }
    }

    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    final maxMonth =
        latestSessionMonth != null && latestSessionMonth.isAfter(currentMonth)
        ? latestSessionMonth
        : currentMonth;
    final canGoForward = _month.isBefore(maxMonth);
    final isNarrowFilterLayout = MediaQuery.sizeOf(context).width < 600;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          sliver: SliverToBoxAdapter(
            child: _CalendarCard(
              month: _month,
              selectedDay: _selectedDay,
              canGoForward: canGoForward,
              sessionsByDay: sessionsByDay,
              exercisesById: exercisesById,
              colors: colors,
              onChangeMonth: _changeMonth,
              onTapDay: (day, inMonth) {
                HapticFeedback.selectionClick();
                setState(() {
                  _selectedDay = _selectedDay == day ? null : day;
                  if (!inMonth) {
                    _month = DateTime(day.year, day.month);
                  }
                });
              },
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          sliver: SliverToBoxAdapter(
            child: GlassCard(
              padding: EdgeInsets.zero,
              borderRadius: BorderRadius.circular(20),
              child: Material(
                type: MaterialType.transparency,
                child: ExpansionTile(
                  leading: Icon(
                    Icons.filter_list_rounded,
                    color: hasFilters ? colors.accent : colors.textSecondary,
                  ),
                  title: const Text('筛选训练记录'),
                  subtitle: Text(
                    hasFilters ? '已应用筛选条件' : '按动作、肌群或日期筛选',
                    style: AppTypography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DropdownButton<String?>(
                          value: activeActionFilter,
                          isExpanded: isNarrowFilterLayout,
                          hint: const Text('全部动作'),
                          underline: const SizedBox.shrink(),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('全部动作'),
                            ),
                            for (final template in orderedTemplates)
                              DropdownMenuItem<String?>(
                                value: template.id,
                                child: Text(
                                  localizedExerciseName(template.name),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _actionFilter = value),
                        ),
                        DropdownButton<String?>(
                          value: activeMuscleFilter,
                          isExpanded: isNarrowFilterLayout,
                          hint: const Text('全部肌群'),
                          underline: const SizedBox.shrink(),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('全部肌群'),
                            ),
                            for (final muscle in muscles)
                              DropdownMenuItem<String?>(
                                value: muscle,
                                child: Text(
                                  localizedMuscleName(muscle),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _muscleFilter = value),
                        ),
                        Semantics(
                          button: true,
                          label: _dateRange == null
                              ? '训练历史日期筛选，未选择日期'
                              : '训练历史日期筛选，${DateFormat('yyyy年MM月dd日').format(_dateRange!.start)}至${DateFormat('yyyy年MM月dd日').format(_dateRange!.end)}',
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDateRangePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                                initialDateRange: _dateRange,
                              );
                              if (picked != null && mounted) {
                                setState(() => _dateRange = picked);
                              }
                            },
                            icon: const Icon(
                              Icons.date_range_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _dateRange == null
                                  ? '日期'
                                  : '${DateFormat('MM/dd').format(_dateRange!.start)}-${DateFormat('MM/dd').format(_dateRange!.end)}',
                            ),
                          ),
                        ),
                        if (hasFilters)
                          TextButton.icon(
                            onPressed: _clearFilters,
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            label: const Text('清除筛选'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (datasetState.hasError)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: _InlineErrorCard(
                message: '动作资料加载失败，训练部位名称暂不可用',
                onRetry: () => ref.invalidate(exerciseDatasetProvider),
              ),
            ),
          ),
        if (_selectedDay != null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  InputChip(
                    label: Text(
                      '${DateFormat('M月d日').format(_selectedDay!)}训练记录',
                    ),
                    onDeleted: () => setState(() => _selectedDay = null),
                  ),
                ],
              ),
            ),
          ),
        if (sessionsState.isLoading && sessions.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (sessionsState.hasError)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 128),
            sliver: SliverToBoxAdapter(
              child: _InlineErrorCard(
                message: '训练记录加载失败',
                onRetry: () => ref.invalidate(workoutSessionsProvider),
              ),
            ),
          )
        else if (sorted.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 128),
            sliver: SliverToBoxAdapter(
              child: GlassCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 30,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hasFilters ? '没有符合筛选的训练' : '这一时期暂无训练记录',
                      style: AppTypography.cardTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasFilters
                          ? '调整日期、动作或肌群筛选条件后重试。'
                          : '完成训练后，每次训练记录和自评都会展示在这里。',
                      textAlign: TextAlign.center,
                      style: AppTypography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    if (hasFilters) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _clearFilters,
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        label: const Text('清除筛选'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 128),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final session = sorted[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Dismissible(
                    key: ValueKey(session.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      decoration: BoxDecoration(
                        color: colors.recoveryHigh.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.white,
                      ),
                    ),
                    onDismissed: (_) => _dismissSession(session.id),
                    child: _HistorySessionCard(
                      session: session,
                      exercisesById: exercisesById,
                      weightUnit: settings.weightUnit,
                      colors: colors,
                      onTap: () => _openSessionDetail(
                        context,
                        session,
                        exercisesById,
                        settings.weightUnit,
                      ),
                    ),
                  ),
                );
              }, childCount: sorted.length),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 128),
          sliver: SliverToBoxAdapter(
            child: _ActivityHeatmapCard(
              sessionsByDay: sessionsByDay,
              heatmapTone: settings.heatmapTone,
              colors: colors,
              onSelectDay: (day) {
                HapticFeedback.selectionClick();
                setState(() {
                  _selectedDay = _selectedDay == day ? null : day;
                  _month = DateTime(day.year, day.month);
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openSessionDetail(
    BuildContext context,
    WorkoutSession session,
    Map<String, ExerciseTemplate> exercisesById,
    WeightUnit weightUnit,
  ) async {
    await showIronGlassSheet<void>(
      context: context,
      builder: (sheetContext) => _SessionDetailSheet(
        session: session,
        exercisesById: exercisesById,
        weightUnit: weightUnit,
        onResumePaused: (session.isPaused || session.isInProgress)
            ? () {
                Navigator.of(sheetContext).pop();
                unawaited(resumePausedWorkoutFlow(context, ref, session));
              }
            : null,
        onSave: (updated) async {
          await ref.read(workoutSessionsProvider.notifier).save(updated);
        },
        onDelete: () async {
          if (mounted) {
            setState(() => _dismissedSessionIds.add(session.id));
          }
          await _deleteSession(session.id);
        },
        onPinAsRoutine: session.isCompleted
            ? () => _pinAsRoutine(context, session, exercisesById)
            : null,
      ),
    );
  }

  Future<void> _pinAsRoutine(
    BuildContext context,
    WorkoutSession session,
    Map<String, ExerciseTemplate> exercisesById,
  ) async {
    final orderedIds = <String>[
      ...session.exerciseOrder,
      ...session.sets.map((s) => s.exerciseId),
    ];
    final ids = <String>[];
    for (final id in orderedIds) {
      final trimmed = id.trim();
      if (trimmed.isNotEmpty && !ids.contains(trimmed)) {
        ids.add(trimmed);
      }
    }
    final exercises = <WorkoutRoutineExercise>[];
    for (final id in ids) {
      final snapshot = exercisesById[id];
      final sets = session.sets.where((s) => s.exerciseId == id).toList();
      if (snapshot == null || sets.isEmpty) continue;
      exercises.add(
        WorkoutRoutineExercise(
          exerciseSnapshot: snapshot,
          defaultSets: sets.length,
          defaultReps: sets.last.reps,
          defaultWeight: sets.last.weight,
        ),
      );
    }
    if (exercises.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('找不到这次训练的动作资料，无法保存为分化计划。')),
        );
      }
      return;
    }

    final name = await showDialog<String>(
      context: context,
      builder: (_) => RoutineNameDialog(
        title: '保存为分化计划',
        initialText:
            '训练 · ${DateFormat('MM月dd日').format(session.startedAt.toLocal())}',
        labelText: '计划名称',
      ),
    );
    if (name == null || !context.mounted) return;
    final now = DateTime.now().toUtc();
    await ref
        .read(workoutRoutineTemplatesProvider.notifier)
        .save(
          WorkoutRoutineTemplate(
            id: const Uuid().v4(),
            name: name,
            sourceSessionId: session.id,
            exercises: exercises,
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已保存为分化计划。')));
    }
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.month,
    required this.selectedDay,
    required this.canGoForward,
    required this.sessionsByDay,
    required this.exercisesById,
    required this.colors,
    required this.onChangeMonth,
    required this.onTapDay,
  });

  final DateTime month;
  final DateTime? selectedDay;
  final bool canGoForward;
  final Map<DateTime, List<WorkoutSession>> sessionsByDay;
  final Map<String, ExerciseTemplate> exercisesById;
  final AppColors colors;
  final ValueChanged<int> onChangeMonth;
  final void Function(DateTime day, bool inMonth) onTapDay;

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(month.year, month.month);
    final offset = firstDay.weekday % 7;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final cellCount = ((offset + daysInMonth + 6) ~/ 7) * 7;

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat('yyyy年M月').format(month),
                  style: AppTypography.cardTitle,
                ),
              ),
              IconButton(
                tooltip: '上个月',
                onPressed: () => onChangeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: '下个月',
                onPressed: canGoForward ? () => onChangeMonth(1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final weekday in const ['日', '一', '二', '三', '四', '五', '六'])
                Expanded(
                  child: Center(
                    child: Text(
                      '周$weekday',
                      style: AppTypography.label.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cellCount,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 54,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemBuilder: (context, index) {
              final date = DateTime(
                firstDay.year,
                firstDay.month,
                1 - offset + index,
              );
              final day = DateTime(date.year, date.month, date.day);
              final daySessions = sessionsByDay[day] ?? const [];
              final parts = _collectDayMuscleLabels(daySessions, exercisesById);
              final inMonth =
                  date.month == month.month && date.year == month.year;
              final selected = selectedDay == day;
              final hasSessions = daySessions.isNotEmpty;
              final dayColor = _dayHighlightColor(
                daySessions,
                exercisesById,
                colors,
              );

              return Semantics(
                button: true,
                selected: selected,
                label: [
                  DateFormat('yyyy年MM月dd日').format(date),
                  if (hasSessions) '训练 ${parts.join('、')}',
                ].join('，'),
                child: Material(
                  color: selected
                      ? colors.accent.withValues(alpha: 0.2)
                      : hasSessions
                      ? dayColor.withValues(alpha: 0.1)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onTapDay(day, inMonth),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? colors.accent
                              : hasSessions
                              ? dayColor.withValues(alpha: 0.55)
                              : colors.cardBorder.withValues(alpha: 0.45),
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${date.day}',
                            style: AppTypography.tabularNumbers(
                              AppTypography.caption.copyWith(
                                color: inMonth
                                    ? colors.textPrimary
                                    : colors.textSecondary.withValues(
                                        alpha: 0.4,
                                      ),
                                fontWeight: hasSessions || selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (hasSessions) ...[
                            const SizedBox(height: 2),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: dayColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            if (parts.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: Text(
                                  parts.first,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.label.copyWith(
                                    fontSize: 9,
                                    color: dayColor,
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _HistorySessionCard extends StatelessWidget {
  const _HistorySessionCard({
    required this.session,
    required this.exercisesById,
    required this.weightUnit,
    required this.colors,
    required this.onTap,
  });

  final WorkoutSession session;
  final Map<String, ExerciseTemplate> exercisesById;
  final WeightUnit weightUnit;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final completedSets = session.sets.where((set) => set.completed).length;
    final parts = _sessionBodyParts(session, exercisesById);
    final statusLabel = session.isCompleted
        ? '已完成'
        : session.isPaused
        ? '已暂停'
        : '进行中';
    final statusColor = session.isCompleted
        ? colors.recoveryLow
        : colors.recoveryMid;
    final dateText = DateFormat(
      'MM月dd日 · HH:mm',
    ).format(session.startedAt.toLocal());
    final volumeLabel = formatVolumeLabel(session.totalVolume, weightUnit);

    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderRadius: BorderRadius.circular(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.fitness_center_rounded,
                  size: 19,
                  color: colors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(dateText, style: AppTypography.cardTitle),
                        ),
                        _BadgePill(label: statusLabel, color: statusColor),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      parts.isEmpty ? '力量训练' : parts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _BadgePill(label: '$completedSets 组', color: colors.textSecondary),
              _BadgePill(label: volumeLabel, color: colors.accent),
              if (session.sleepQuality != null)
                _BadgePill(
                  label: '睡眠 ${session.sleepQuality}/5',
                  color: colors.recoveryLow,
                ),
              if (session.energyLevel != null)
                _BadgePill(
                  label: '精力 ${session.energyLevel}/5',
                  color: colors.accent,
                ),
            ],
          ),
          if (session.notes != null && session.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              session.notes!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.tabularNumbers(
          AppTypography.label.copyWith(color: color),
        ),
      ),
    );
  }
}

class _SessionDetailSheet extends StatefulWidget {
  const _SessionDetailSheet({
    required this.session,
    required this.exercisesById,
    required this.weightUnit,
    required this.onSave,
    required this.onDelete,
    this.onResumePaused,
    this.onPinAsRoutine,
  });

  final WorkoutSession session;
  final Map<String, ExerciseTemplate> exercisesById;
  final WeightUnit weightUnit;
  final Future<void> Function(WorkoutSession updated) onSave;
  final Future<void> Function() onDelete;
  final VoidCallback? onResumePaused;
  final Future<void> Function()? onPinAsRoutine;

  @override
  State<_SessionDetailSheet> createState() => _SessionDetailSheetState();
}

class _SessionDetailSheetState extends State<_SessionDetailSheet> {
  static const List<SetType> _setTypeOrder = <SetType>[
    SetType.working,
    SetType.warmup,
    SetType.drop,
    SetType.failure,
  ];

  late TextEditingController _notesController;
  late List<_EditableSet> _sets;
  int? _sleepQuality;
  int? _energyLevel;
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sleepQuality = widget.session.sleepQuality;
    _energyLevel = widget.session.energyLevel;
    _notesController = TextEditingController(text: widget.session.notes ?? '');
    _sets = [
      for (final set in widget.session.sets)
        _EditableSet(set: set, unit: widget.weightUnit),
    ];
  }

  @override
  void dispose() {
    _notesController.dispose();
    for (final entry in _sets) {
      entry.dispose();
    }
    super.dispose();
  }

  Future<void> _saveChanges() async {
    if (_saving) return;
    final parsedSets = <ExerciseSet>[];
    for (var i = 0; i < _sets.length; i++) {
      final draft = _sets[i];
      final reps = int.tryParse(draft.reps.text.trim()) ?? 0;
      final enteredWeight = double.tryParse(draft.weight.text.trim()) ?? -1;
      if (reps <= 0 || !enteredWeight.isFinite || enteredWeight < 0) {
        setState(() => _errorText = '请填写有效的次数和重量。');
        return;
      }
      parsedSets.add(
        draft.source.copyWith(
          setIndex: i,
          reps: reps,
          weight: displayWeightToKg(enteredWeight, widget.weightUnit),
          unit: widget.weightUnit,
          completed: draft.completed,
          setType: draft.setType,
        ),
      );
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      final trimmedNotes = _notesController.text.trim();
      final updated = widget.session.copyWith(
        sets: parsedSets,
        sleepQuality: _sleepQuality,
        energyLevel: _energyLevel,
        notes: trimmedNotes.isEmpty ? null : trimmedNotes,
      );
      await widget.onSave(updated);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除此次训练记录？'),
        content: const Text('删除后无法恢复该次训练的动作组数与统计数据。'),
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
    await widget.onDelete();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    final titleDate = DateFormat(
      'yyyy年MM月dd日 · HH:mm',
    ).format(widget.session.startedAt.toLocal());

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('训练详情与编辑', style: AppTypography.sectionTitle),
                      const SizedBox(height: 2),
                      Text(
                        titleDate,
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onPinAsRoutine != null)
                  IconButton(
                    tooltip: '保存为分化计划',
                    onPressed: () => widget.onPinAsRoutine!.call(),
                    icon: const Icon(Icons.push_pin_outlined),
                  ),
                IconButton(
                  tooltip: '删除记录',
                  onPressed: _confirmDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: colors.recoveryHigh,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.onResumePaused != null) ...[
                    FilledButton.icon(
                      onPressed: widget.onResumePaused,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('继续训练'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text('睡眠质量', style: AppTypography.bodyStrong),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var score = 1; score <= 5; score++)
                        ChoiceChip(
                          key: ValueKey('detail-sleep-$score'),
                          label: Text('$score'),
                          selected: _sleepQuality == score,
                          onSelected: (_) => setState(
                            () => _sleepQuality = _sleepQuality == score
                                ? null
                                : score,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('精力状态', style: AppTypography.bodyStrong),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var score = 1; score <= 5; score++)
                        ChoiceChip(
                          key: ValueKey('detail-energy-$score'),
                          label: Text('$score'),
                          selected: _energyLevel == score,
                          onSelected: (_) => setState(
                            () => _energyLevel = _energyLevel == score
                                ? null
                                : score,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: '训练备注',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('动作组明细', style: AppTypography.bodyStrong),
                  const SizedBox(height: 8),
                  if (_sets.isEmpty)
                    Text(
                      '该训练暂无动作组记录。',
                      style: AppTypography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    )
                  else
                    for (var i = 0; i < _sets.length; i++) ...[
                      _EditableSetRow(
                        index: i,
                        draft: _sets[i],
                        exerciseName: localizedExerciseName(
                          widget
                                  .exercisesById[_sets[i].source.exerciseId]
                                  ?.name ??
                              _sets[i].source.exerciseId,
                        ),
                        weightUnit: widget.weightUnit,
                        canDelete: _sets.length > 1,
                        onCycleType: () {
                          final idx = _setTypeOrder.indexOf(_sets[i].setType);
                          setState(() {
                            _sets[i].setType =
                                _setTypeOrder[(idx + 1) % _setTypeOrder.length];
                          });
                        },
                        onToggleCompleted: (val) {
                          setState(() => _sets[i].completed = val);
                        },
                        onDelete: () {
                          setState(() {
                            final removed = _sets.removeAt(i);
                            removed.dispose();
                          });
                        },
                      ),
                      const SizedBox(height: 8),
                    ],
                  const SizedBox(height: 8),
                  if (_errorText != null) ...[
                    Text(
                      _errorText!,
                      style: AppTypography.caption.copyWith(
                        color: colors.recoveryHigh,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('取消'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _saving ? null : _saveChanges,
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accent,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('保存修改'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditableSet {
  _EditableSet({required ExerciseSet set, required WeightUnit unit})
    : source = set,
      completed = set.completed,
      setType = set.setType,
      weight = TextEditingController(
        text: kgToDisplayWeight(set.weight, unit).toStringAsFixed(1),
      ),
      reps = TextEditingController(text: '${set.reps}');

  final ExerciseSet source;
  final TextEditingController weight;
  final TextEditingController reps;
  bool completed;
  SetType setType;

  void dispose() {
    weight.dispose();
    reps.dispose();
  }
}

class _EditableSetRow extends StatelessWidget {
  const _EditableSetRow({
    required this.index,
    required this.draft,
    required this.exerciseName,
    required this.weightUnit,
    required this.canDelete,
    required this.onCycleType,
    required this.onToggleCompleted,
    required this.onDelete,
  });

  final int index;
  final _EditableSet draft;
  final String exerciseName;
  final WeightUnit weightUnit;
  final bool canDelete;
  final VoidCallback onCycleType;
  final ValueChanged<bool> onToggleCompleted;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final code = switch (draft.setType) {
      SetType.warmup => 'W',
      SetType.working => 'N',
      SetType.drop => 'D',
      SetType.failure => 'F',
    };

    return GlassCard(
      padding: const EdgeInsets.all(10),
      borderRadius: BorderRadius.circular(16),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Row(
            children: [
              InkWell(
                onTap: onCycleType,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    code,
                    style: AppTypography.label.copyWith(color: colors.accent),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${index + 1}. $exerciseName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyStrong,
                ),
              ),
              Checkbox(
                value: draft.completed,
                onChanged: (value) => onToggleCompleted(value ?? false),
              ),
              if (canDelete)
                IconButton(
                  tooltip: '删除这一组',
                  onPressed: onDelete,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: draft.weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '重量 (${weightUnit.name})',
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

class _InlineErrorCard extends StatelessWidget {
  const _InlineErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: colors.recoveryHigh,
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(message, style: AppTypography.body),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('重试'),
          ),
        ],
      ),
    );
  }
}

class _ActivityHeatmapCard extends StatelessWidget {
  const _ActivityHeatmapCard({
    required this.sessionsByDay,
    required this.heatmapTone,
    required this.colors,
    required this.onSelectDay,
  });

  final Map<DateTime, List<WorkoutSession>> sessionsByDay;
  final String heatmapTone;
  final AppColors colors;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayLocal = DateTime(now.year, now.month, now.day);
    final thisMonday = todayLocal.subtract(
      Duration(days: todayLocal.weekday - 1),
    );
    final firstLocal = thisMonday.subtract(const Duration(days: 11 * 7));
    final firstUtc = dayKey(firstLocal);
    final todayUtc = dayKey(todayLocal);

    final gridDays = List<DateTime>.generate(
      12 * 7,
      (i) => shiftDays(firstUtc, i),
    );
    final pastDays = <DateTime>[
      for (final d in gridDays)
        if (!d.isAfter(todayUtc)) d,
    ];

    final load = <DateTime, double>{};
    final active = <DateTime>{};
    for (final entry in sessionsByDay.entries) {
      final completed = entry.value.where((s) => s.isCompleted).toList();
      if (completed.isEmpty) continue;
      final key = dayKey(entry.key);
      active.add(key);
      final dayVol = completed.fold<double>(
        0,
        (sum, s) => sum + s.totalVolume,
      );
      if (dayVol > 0) {
        load[key] = dayVol;
      }
    }

    final rawLevels = heatLevelsForPeriod(
      days: pastDays,
      load: load,
      active: active,
    );
    final paddedLevels = <int>[
      ...rawLevels,
      for (var i = pastDays.length; i < gridDays.length; i++) -1,
    ];

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      borderRadius: BorderRadius.circular(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('近 12 周训练热力格子', style: AppTypography.cardTitle),
              const Spacer(),
              HeatmapLegend(
                tone: heatmapTone,
                lowLabel: '少',
                highLabel: '多',
              ),
            ],
          ),
          const SizedBox(height: 12),
          CalendarHeatmap(
            levels: paddedLevels,
            firstDay: firstUtc,
            labels: true,
            tone: heatmapTone,
            onTapDay: (index) {
              if (index < 0 || index >= pastDays.length) return;
              final utc = pastDays[index];
              onSelectDay(DateTime(utc.year, utc.month, utc.day));
            },
          ),
        ],
      ),
    );
  }
}

List<String> _sessionBodyParts(
  WorkoutSession session,
  Map<String, ExerciseTemplate> exercisesById,
) {
  final labels = <String>{};
  for (final set in session.sets) {
    final exercise = exercisesById[set.exerciseId];
    if (exercise == null) continue;
    final bodyPart = exercise.bodyPart?.trim();
    if (bodyPart != null && bodyPart.isNotEmpty) {
      labels.add(localizedBodyPartName(bodyPart));
    } else {
      labels.addAll(exercise.targetMuscleIds.map(localizedMuscleName));
    }
  }
  return labels.toList()..sort();
}

List<String> _collectDayMuscleLabels(
  List<WorkoutSession> daySessions,
  Map<String, ExerciseTemplate> exercisesById,
) {
  final labels = <String>{};
  for (final session in daySessions) {
    labels.addAll(_sessionBodyParts(session, exercisesById));
  }
  return labels.toList()..sort();
}

Color _dayHighlightColor(
  List<WorkoutSession> daySessions,
  Map<String, ExerciseTemplate> exercisesById,
  AppColors colors,
) {
  if (daySessions.isEmpty) return colors.accent;
  final allPaused = daySessions.every((s) => !s.isCompleted);
  if (allPaused) return colors.recoveryMid;

  for (final session in daySessions) {
    for (final set in session.sets) {
      final ex = exercisesById[set.exerciseId];
      final part = ex?.bodyPart?.trim().toLowerCase();
      if (part == 'chest') return colors.accent;
      if (part == 'back') return const Color(0xFF0EA5E9);
      if (part == 'upper legs' || part == 'lower legs') {
        return colors.recoveryLow;
      }
      if (part == 'shoulders') return colors.recoveryMid;
      if (part == 'upper arms' || part == 'lower arms') {
        return const Color(0xFF8B5CF6);
      }
    }
  }
  return colors.accent;
}
