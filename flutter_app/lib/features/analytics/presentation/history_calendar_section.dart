import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/export/platform_export_service.dart';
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
import '../../../core/ui/motion/bouncy_dialog.dart';
import '../../../core/ui/motion/iron_haptics.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../exercises/presentation/exercise_media_stage.dart';
import '../../heatmap/presentation/gymmane/calendar_heatmap.dart';
import '../../heatmap/presentation/gymmane/heat_norm.dart';
import '../../workout/application/weight_utils.dart';
import '../../workout/presentation/routine_name_dialog.dart';
import '../../workout/presentation/workout_launcher.dart';
import '../domain/workout_history_filter.dart';
import 'workout_share_poster.dart';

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
  int _monthTransitionDir = 1;
  DateTime? _selectedDay;
  DateTimeRange? _dateRange;
  String? _actionFilter;
  String? _muscleFilter;
  final Set<String> _dismissedSessionIds = <String>{};

  void _changeMonth(int delta) {
    if (delta == 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _monthTransitionDir = delta > 0 ? 1 : -1;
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

    final exercisesById = buildExerciseLookup(
      datasetTemplates: dataset,
      savedTemplates: savedTemplates,
    );

    final visibleSessions = sessions
        .where((session) => !_dismissedSessionIds.contains(session.id))
        .toList(growable: false);

    final referencedIds = <String>{
      for (final session in visibleSessions)
        for (final set in session.sets)
          if (set.exerciseId.trim().isNotEmpty)
            canonicalTalktoFitIdFor(set.exerciseId),
    };
    final canonicalSaved = canonicalizeLibraryExercises(
      dataset: dataset,
      saved: savedTemplates,
    );
    final filterTemplates = uniqueExerciseTemplatesById(<ExerciseTemplate>[
      ...canonicalSaved,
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
              transitionDir: _monthTransitionDir,
              selectedDay: _selectedDay,
              canGoForward: canGoForward,
              sessionsByDay: sessionsByDay,
              exercisesById: exercisesById,
              colors: colors,
              onChangeMonth: _changeMonth,
              onTapDay: (day, inMonth) {
                HapticFeedback.selectionClick();
                setState(() {
                  _selectedDay = day;
                  if (!inMonth) {
                    _monthTransitionDir =
                        DateTime(day.year, day.month).isAfter(_month) ? 1 : -1;
                    _month = DateTime(day.year, day.month);
                  }
                });
                final daySessions = sessionsByDay[day] ?? const <WorkoutSession>[];
                unawaited(
                  _openDayWorkoutsSheet(
                    context: context,
                    day: day,
                    daySessions: daySessions,
                    exercisesById: exercisesById,
                    weightUnit: settings.weightUnit,
                  ),
                );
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
                      onResume: session.isUnfinished
                          ? () => unawaited(
                              resumePausedWorkoutFlow(context, ref, session),
                            )
                          : null,
                      onTap: () {
                        final local = session.startedAt.toLocal();
                        final sessionDay = DateTime(
                          local.year,
                          local.month,
                          local.day,
                        );
                        unawaited(
                          _openDayWorkoutsSheet(
                            context: context,
                            day: sessionDay,
                            daySessions: [session],
                            exercisesById: exercisesById,
                            weightUnit: settings.weightUnit,
                          ),
                        );
                      },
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

  Future<void> _openDayWorkoutsSheet({
    required BuildContext context,
    required DateTime day,
    required List<WorkoutSession> daySessions,
    required Map<String, ExerciseTemplate> exercisesById,
    required WeightUnit weightUnit,
  }) async {
    final parentContext = context;
    await showIronGlassSheet<void>(
      context: context,
      builder: (sheetContext) => _DayWorkoutsSheet(
        day: day,
        sessions: daySessions,
        exercisesById: exercisesById,
        weightUnit: weightUnit,
        onBackfillDay: () {
          Navigator.of(sheetContext).pop();
          if (parentContext.mounted) {
            unawaited(backfillWorkoutForDateFlow(parentContext, ref, day));
          }
        },
        onShareSession: (session) async {
          final result = await captureAndSaveWorkoutPoster(
            context: sheetContext,
            ref: ref,
            session: session,
            exercisesById: exercisesById,
            weightUnit: weightUnit,
          );
          if (sheetContext.mounted) {
            _handleShareResultToast(sheetContext, result);
          } else if (parentContext.mounted) {
            _handleShareResultToast(parentContext, result);
          }
        },
        onEditSession: (session) {
          Navigator.of(sheetContext).pop();
          if (parentContext.mounted) {
            unawaited(editWorkoutSessionFlow(parentContext, ref, session));
          }
        },
        onResumeSession: (session) {
          Navigator.of(sheetContext).pop();
          if (parentContext.mounted) {
            unawaited(resumePausedWorkoutFlow(parentContext, ref, session));
          }
        },
        onPinAsRoutine: (session) async {
          await _pinAsRoutine(sheetContext, session, exercisesById);
        },
        onDeleteSession: (session) async {
          final confirmed = await showIronBouncyDialog<bool>(
            context: sheetContext,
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
          if (confirmed != true) return;
          if (mounted) {
            setState(() => _dismissedSessionIds.add(session.id));
          }
          await _deleteSession(session.id);
          if (sheetContext.mounted) {
            Navigator.of(sheetContext).pop();
          }
        },
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.month,
    required this.transitionDir,
    required this.selectedDay,
    required this.canGoForward,
    required this.sessionsByDay,
    required this.exercisesById,
    required this.colors,
    required this.onChangeMonth,
    required this.onTapDay,
  });

  final DateTime month;
  final int transitionDir;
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
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final vx = details.primaryVelocity ?? 0;
          if (vx < -240 && canGoForward) {
            onChangeMonth(1);
          } else if (vx > 240) {
            onChangeMonth(-1);
          }
        },
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        DateFormat('yyyy年M月').format(month),
                        style: AppTypography.cardTitle,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '左右滑动切月',
                        style: AppTypography.label.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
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
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final begin = Offset(transitionDir >= 0 ? 0.14 : -0.14, 0);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: begin,
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              child: GridView.builder(
                key: ValueKey('cal-grid-${month.year}-${month.month}'),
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
                  final parts = _collectDayMuscleLabels(
                    daySessions,
                    exercisesById,
                  );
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
            ),
          ],
        ),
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
    this.onResume,
  });

  final WorkoutSession session;
  final Map<String, ExerciseTemplate> exercisesById;
  final WeightUnit weightUnit;
  final AppColors colors;
  final VoidCallback onTap;
  final VoidCallback? onResume;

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
          if (onResume != null) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                key: Key('history-card-resume-${session.id}'),
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: const Text('继续训练'),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent.withValues(alpha: 0.16),
                  foregroundColor: colors.accent,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                ),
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

class _DayWorkoutsSheet extends StatefulWidget {
  const _DayWorkoutsSheet({
    required this.day,
    required this.sessions,
    required this.exercisesById,
    required this.weightUnit,
    required this.onBackfillDay,
    required this.onShareSession,
    required this.onEditSession,
    required this.onResumeSession,
    required this.onPinAsRoutine,
    required this.onDeleteSession,
  });

  final DateTime day;
  final List<WorkoutSession> sessions;
  final Map<String, ExerciseTemplate> exercisesById;
  final WeightUnit weightUnit;
  final VoidCallback onBackfillDay;
  final Future<void> Function(WorkoutSession session) onShareSession;
  final ValueChanged<WorkoutSession> onEditSession;
  final ValueChanged<WorkoutSession> onResumeSession;
  final Future<void> Function(WorkoutSession session) onPinAsRoutine;
  final Future<void> Function(WorkoutSession session) onDeleteSession;

  @override
  State<_DayWorkoutsSheet> createState() => _DayWorkoutsSheetState();
}

class _DayWorkoutsSheetState extends State<_DayWorkoutsSheet> {
  static const List<String> _weekdaysZh = <String>[
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
    '周日',
  ];

  String? _sharingSessionId;

  Future<void> _handleShare(WorkoutSession session) async {
    if (_sharingSessionId != null) return;
    setState(() => _sharingSessionId = session.id);
    try {
      await widget.onShareSession(session);
    } finally {
      if (mounted) {
        setState(() => _sharingSessionId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final weekday = _weekdaysZh[(widget.day.weekday - 1).clamp(0, 6)];
    final totalVolume = widget.sessions.fold<double>(
      0,
      (sum, session) => sum + session.totalVolume,
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${DateFormat('yyyy年M月d日').format(widget.day)} · $weekday',
                        style: AppTypography.sectionTitle,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.sessions.isEmpty
                            ? '当天无训练记录'
                            : '${widget.sessions.length} 次训练 · 总容量 ${formatVolumeLabel(totalVolume, widget.weightUnit)}',
                        style: AppTypography.tabularNumbers(
                          AppTypography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.sessions.isNotEmpty)
                  TextButton.icon(
                    key: const Key('day-sheet-backfill-button'),
                    onPressed: widget.onBackfillDay,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('补记'),
                  ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (widget.sessions.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 34),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.event_note_outlined,
                    size: 36,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(height: 10),
                  Text('当天暂无训练记录', style: AppTypography.cardTitle),
                  const SizedBox(height: 4),
                  Text(
                    '忘记当天记录也没关系，现在即可补记这一天的训练内容。',
                    style: AppTypography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    key: const Key('day-sheet-backfill-button'),
                    onPressed: widget.onBackfillDay,
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                    label: const Text('补记当日训练'),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(180, 44),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: widget.sessions.length,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final session = widget.sessions[index];
                  return _DaySessionSection(
                    session: session,
                    exercisesById: widget.exercisesById,
                    weightUnit: widget.weightUnit,
                    colors: colors,
                    isSharing: _sharingSessionId == session.id,
                    onEdit: () => widget.onEditSession(session),
                    onShare: session.isCompleted
                        ? () => _handleShare(session)
                        : null,
                    onResume: (session.isPaused || session.isInProgress)
                        ? () => widget.onResumeSession(session)
                        : null,
                    onPin: session.isCompleted
                        ? () => widget.onPinAsRoutine(session)
                        : null,
                    onDelete: () => widget.onDeleteSession(session),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _DaySessionSection extends StatelessWidget {
  const _DaySessionSection({
    required this.session,
    required this.exercisesById,
    required this.weightUnit,
    required this.colors,
    required this.onEdit,
    required this.onDelete,
    this.isSharing = false,
    this.onShare,
    this.onResume,
    this.onPin,
  });

  final WorkoutSession session;
  final Map<String, ExerciseTemplate> exercisesById;
  final WeightUnit weightUnit;
  final AppColors colors;
  final bool isSharing;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onShare;
  final VoidCallback? onResume;
  final VoidCallback? onPin;

  List<String> _orderedExerciseIds() {
    final ordered = <String>[];
    final seen = <String>{};
    for (final id in session.exerciseOrder) {
      if (id.trim().isNotEmpty && seen.add(id)) {
        ordered.add(id);
      }
    }
    for (final set in session.sets) {
      if (set.exerciseId.trim().isNotEmpty && seen.add(set.exerciseId)) {
        ordered.add(set.exerciseId);
      }
    }
    return ordered;
  }

  @override
  Widget build(BuildContext context) {
    final setsByExercise = <String, List<ExerciseSet>>{};
    for (final set in session.sets) {
      setsByExercise.putIfAbsent(set.exerciseId, () => []).add(set);
    }
    final orderedIds = _orderedExerciseIds();
    final timeLabel = DateFormat('HH:mm').format(session.startedAt.toLocal());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _BadgePill(label: timeLabel, color: colors.textSecondary),
            _BadgePill(
              label: formatVolumeLabel(session.totalVolume, weightUnit),
              color: colors.accent,
            ),
            if (session.sleepQuality != null)
              _BadgePill(
                label: '睡 ${session.sleepQuality}',
                color: colors.recoveryLow,
              ),
            if (session.energyLevel != null)
              _BadgePill(
                label: '精 ${session.energyLevel}',
                color: colors.accent,
              ),
          ],
        ),
        if (session.notes != null && session.notes!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            session.notes!.trim(),
            style: AppTypography.caption.copyWith(color: colors.textSecondary),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (onResume != null)
              FilledButton.icon(
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('继续训练'),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                ),
              ),
            FilledButton.tonalIcon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('修改训练'),
            ),
            if (onShare != null)
              FilledButton.tonalIcon(
                key: const Key('day-session-share-button'),
                onPressed: isSharing ? null : onShare,
                icon: isSharing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.share_rounded, size: 16),
                label: Text(isSharing ? '保存中...' : '分享'),
              ),
            if (onPin != null)
              IconButton(
                tooltip: '保存为分化计划',
                onPressed: onPin,
                icon: const Icon(Icons.push_pin_outlined),
              ),
            IconButton(
              tooltip: '删除记录',
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                color: colors.recoveryHigh,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < orderedIds.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _DayExerciseSummaryCard(
            exerciseId: orderedIds[i],
            template: exercisesById[orderedIds[i]],
            sets: List<ExerciseSet>.of(
              setsByExercise[orderedIds[i]] ?? const <ExerciseSet>[],
            )..sort((a, b) => a.setIndex.compareTo(b.setIndex)),
            weightUnit: weightUnit,
            colors: colors,
          ),
        ],
      ],
    );
  }
}

class _DayExerciseSummaryCard extends StatelessWidget {
  const _DayExerciseSummaryCard({
    required this.exerciseId,
    required this.template,
    required this.sets,
    required this.weightUnit,
    required this.colors,
  });

  final String exerciseId;
  final ExerciseTemplate? template;
  final List<ExerciseSet> sets;
  final WeightUnit weightUnit;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final activeSets = sets.where((set) => set.completed).toList();
    final displaySets = activeSets.isNotEmpty ? activeSets : sets;
    final volume = displaySets.fold<double>(0, (sum, s) => sum + s.volume);
    final maxWeight = displaySets.fold<double>(
      0,
      (best, s) => s.effectiveWeight > best ? s.effectiveWeight : best,
    );
    final usesPerSide = displaySets.any((s) => s.isPerSideWeight);
    final title = template != null
        ? localizedExerciseName(template!.name)
        : exerciseId;
    final subtitle = template == null
        ? ''
        : [
            localizedEquipment(template!.equipment),
            localizedMuscleNames(template!.targetMuscleIds),
          ].where((part) => part.isNotEmpty).join(' · ');

    return GlassCard(
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (template != null)
                ExerciseMediaStage(
                  exercise: template!,
                  animate: false,
                  size: 44,
                )
              else
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.fitness_center_rounded,
                    size: 20,
                    color: colors.accent,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _BadgePill(
                label: '${displaySets.length} 组',
                color: colors.textSecondary,
              ),
              _BadgePill(
                label: '最高 ${formatWeightLabel(maxWeight, weightUnit)}',
                color: colors.accent,
              ),
              _BadgePill(
                label: '容量 ${formatVolumeLabel(volume, weightUnit)}',
                color: colors.recoveryLow,
              ),
              if (usesPerSide)
                _BadgePill(label: '单边 ×2', color: colors.recoveryMid),
            ],
          ),
          if (displaySets.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              displaySets
                  .map((s) {
                    final display = kgToDisplayWeight(s.weight, weightUnit);
                    final weightText = (display - display.roundToDouble()).abs() < 0.05
                        ? display.round().toString()
                        : display.toStringAsFixed(1);
                    return '$weightText${s.isPerSideWeight ? '(单边)' : ''}×${s.reps}';
                  })
                  .join('  ·  '),
              style: AppTypography.tabularNumbers(
                AppTypography.caption.copyWith(color: colors.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

void _handleShareResultToast(
  BuildContext context,
  PlatformFileSaveResult result,
) {
  switch (result.status) {
    case PlatformFileSaveStatus.saved:
      IronHaptics.commit();
      _showFloatingToast(
        context,
        message: '保存成功',
        icon: Icons.check_circle_rounded,
      );
    case PlatformFileSaveStatus.cancelled:
      break;
    case PlatformFileSaveStatus.unavailable:
      _showFloatingToast(
        context,
        message: '当前平台暂不支持保存到相册',
        icon: Icons.info_outline_rounded,
      );
    case PlatformFileSaveStatus.failed:
      _showFloatingToast(
        context,
        message: result.errorMessage?.isNotEmpty == true
            ? '保存失败：${result.errorMessage}'
            : '保存失败，请稍后重试',
        icon: Icons.error_outline_rounded,
      );
  }
}

void _showFloatingToast(
  BuildContext context, {
  required String message,
  required IconData icon,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _FloatingToastOverlay(
      message: message,
      icon: icon,
      onDismissed: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

class _FloatingToastOverlay extends StatefulWidget {
  const _FloatingToastOverlay({
    required this.message,
    required this.icon,
    required this.onDismissed,
  });

  final String message;
  final IconData icon;
  final VoidCallback onDismissed;

  @override
  State<_FloatingToastOverlay> createState() => _FloatingToastOverlayState();
}

class _FloatingToastOverlayState extends State<_FloatingToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onDismissed();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppColors.of(context);
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 44, left: 24, right: 24),
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final t = _controller.value;
                final double opacity;
                if (t < 0.1) {
                  opacity = (t / 0.1).clamp(0.0, 1.0);
                } else if (t > 0.85) {
                  opacity = ((1.0 - t) / 0.15).clamp(0.0, 1.0);
                } else {
                  opacity = 1.0;
                }
                return Opacity(opacity: opacity, child: child);
              },
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xEE182030)
                        : const Color(0xEE1C2433),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: colors.accent.withValues(alpha: 0.45),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.icon, size: 18, color: colors.accent),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          widget.message,
                          style: AppTypography.bodyStrong.copyWith(
                            color: Colors.white,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
