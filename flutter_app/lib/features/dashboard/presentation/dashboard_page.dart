import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/export/backup_codec.dart';
import '../../../core/models/body_metric.dart';
import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_set.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/models/workout_routine_template.dart';
import '../../workout/application/personal_records.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/providers/notification_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/providers/export_providers.dart';
import '../../../core/export/platform_export_service.dart';
import '../../../core/settings/app_settings.dart';
import '../../heatmap/application/muscle_load_aggregator.dart';
import '../../heatmap/domain/muscle_region.dart';
import '../../heatmap/presentation/widgets/muscle_heatmap.dart';
import '../../workout/presentation/active_workout_page.dart';
import '../../workout/presentation/workout_setup_page.dart';
import '../../workout/presentation/routine_name_dialog.dart';
import '../../exercises/data/exercise_catalog.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_explorer_page.dart';
import '../../exercises/presentation/exercise_localization.dart';

final selectedHeatmapRegionProvider = StateProvider<String?>((ref) => null);
final selectedMuscleViewProvider = StateProvider<MuscleView>(
  (ref) => MuscleView.front,
);
final heatmapDateRangeProvider = StateProvider<DateTimeRange?>((ref) => null);
final templateOrderProvider = StateProvider<List<String>>((ref) => const []);
final dashboardTabProvider = StateProvider<int>((ref) => 0);

List<ExerciseTemplate> uniqueExerciseTemplatesById(
  Iterable<ExerciseTemplate> templates,
) {
  final byId = <String, ExerciseTemplate>{};
  for (final template in templates) {
    if (template.id.trim().isEmpty) continue;
    byId.putIfAbsent(template.id, () => template);
  }
  return byId.values.toList(growable: false);
}

List<String> uniqueNonEmptyIds(Iterable<String> values) {
  final unique = <String>{};
  for (final value in values) {
    final normalized = value.trim();
    if (normalized.isNotEmpty) unique.add(normalized);
  }
  return unique.toList(growable: false);
}

List<ExerciseTemplate> orderExerciseTemplates(
  List<ExerciseTemplate> templates,
  List<String> order,
) {
  final byId = {
    for (final template in uniqueExerciseTemplatesById(templates))
      template.id: template,
  };
  final ordered = <ExerciseTemplate>[];
  for (final id in order) {
    final template = byId.remove(id);
    if (template != null) ordered.add(template);
  }
  final remaining = byId.values.toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return [...ordered, ...remaining];
}

List<WorkoutSession> filterWorkoutSessions({
  required List<WorkoutSession> sessions,
  required List<ExerciseTemplate> templates,
  DateTimeRange? dateRange,
  String? actionId,
  String? muscleId,
}) {
  bool matchesDate(DateTime date) {
    if (dateRange == null) return true;
    final local = date.toLocal();
    final start = DateTime(
      dateRange.start.year,
      dateRange.start.month,
      dateRange.start.day,
    );
    final end = DateTime(
      dateRange.end.year,
      dateRange.end.month,
      dateRange.end.day,
      23,
      59,
      59,
      999,
    );
    return !local.isBefore(start) && !local.isAfter(end);
  }

  return sessions.where((session) {
    if (!matchesDate(session.startedAt)) return false;
    if (actionId != null &&
        session.sets.every((set) => set.exerciseId != actionId)) {
      return false;
    }
    if (muscleId != null) {
      final exerciseIds = session.sets.map((set) => set.exerciseId).toSet();
      final hasMuscle = templates.any(
        (template) =>
            exerciseIds.contains(template.id) &&
            uniqueNonEmptyIds(template.targetMuscleIds).contains(muscleId),
      );
      if (!hasMuscle) return false;
    }
    return true;
  }).toList();
}

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(dashboardTabProvider);
    final pages = <Widget>[
      const _OverviewPage(),
      const _WorkoutLogPage(),
      const _HistoryPage(),
      const _SettingsPage(),
    ];
    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) =>
            ref.read(dashboardTabProvider.notifier).state = index,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: '概览',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: '训练',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded),
            label: '历史',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: '设置',
          ),
        ],
      ),
    );
  }
}

class _OverviewPage extends ConsumerWidget {
  const _OverviewPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final templates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final now = DateTime.now();
    final weekStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final weekSessions = sessions
        .where((session) => !session.startedAt.toLocal().isBefore(weekStart))
        .toList(growable: false);
    final heatmapRange = ref.watch(heatmapDateRangeProvider);
    final heatmapEnd = heatmapRange?.end == null
        ? DateTime.now()
        : DateTime(
            heatmapRange!.end.year,
            heatmapRange.end.month,
            heatmapRange.end.day,
            23,
            59,
            59,
            999,
          );
    final heatmapStart =
        heatmapRange?.start ??
        DateTime.now().subtract(const Duration(days: 28));
    final scores = aggregateMuscleScores(
      sessions: sessions,
      templates: templates,
      rangeStart: heatmapStart,
      rangeEnd: heatmapEnd,
    );
    final selectedRegionId = ref.watch(selectedHeatmapRegionProvider);
    final selectedView = ref.watch(selectedMuscleViewProvider);
    final recent = [...sessions]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final selected = selectedRegionId == null
        ? null
        : muscleRegions.cast<MuscleRegion?>().firstWhere(
            (region) => region?.regionId == selectedRegionId,
            orElse: () => null,
          );
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            titleSpacing: 20,
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '训练概览',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                ),
                Text(
                  '离线记录 · 本地优先',
                  style: TextStyle(fontSize: 12, color: Color(0xff8f95a8)),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: '进入训练',
                icon: const Icon(Icons.fitness_center_rounded),
                onPressed: () =>
                    ref.read(dashboardTabProvider.notifier).state = 1,
              ),
              const SizedBox(width: 12),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _SummaryRow(
                  sessions: weekSessions,
                  totalVolume: totalCompletedVolume(weekSessions),
                  unit:
                      ref.watch(appSettingsProvider).valueOrNull?.weightUnit ??
                      WeightUnit.kg,
                ),
                const Gap(12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () =>
                        ref.read(dashboardTabProvider.notifier).state = 1,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('进入训练'),
                  ),
                ),
                const Gap(16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '肌肉训练热力图',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Tooltip(
                                message: '分数来自已完成训练组',
                                child: Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Gap(12),
                        Center(
                          child: SegmentedButton<MuscleView>(
                            segments: const [
                              ButtonSegment(
                                value: MuscleView.front,
                                label: Text('前视'),
                              ),
                              ButtonSegment(
                                value: MuscleView.back,
                                label: Text('后视'),
                              ),
                            ],
                            selected: {selectedView},
                            onSelectionChanged: (selection) {
                              ref
                                      .read(selectedMuscleViewProvider.notifier)
                                      .state =
                                  selection.first;
                              ref
                                      .read(
                                        selectedHeatmapRegionProvider.notifier,
                                      )
                                      .state =
                                  null;
                            },
                          ),
                        ),
                        const Gap(12),
                        Semantics(
                          button: true,
                          label: heatmapRange == null
                              ? '热力图日期范围，最近 28 天'
                              : '热力图日期范围，${DateFormat('yyyy年MM月dd日').format(heatmapRange.start)}至${DateFormat('yyyy年MM月dd日').format(heatmapRange.end)}',
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  final picked = await showDateRangePicker(
                                    context: context,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime.now(),
                                    initialDateRange: heatmapRange,
                                  );
                                  if (picked != null && context.mounted) {
                                    ref
                                            .read(
                                              heatmapDateRangeProvider.notifier,
                                            )
                                            .state =
                                        picked;
                                  }
                                },
                                icon: const Icon(
                                  Icons.date_range_rounded,
                                  size: 17,
                                ),
                                label: Text(
                                  heatmapRange == null
                                      ? '最近 28 天'
                                      : '${DateFormat('MM/dd').format(heatmapRange.start)}-${DateFormat('MM/dd').format(heatmapRange.end)}',
                                ),
                              ),
                              if (heatmapRange != null)
                                IconButton(
                                  tooltip: '恢复最近 28 天',
                                  onPressed: () =>
                                      ref
                                              .read(
                                                heatmapDateRangeProvider
                                                    .notifier,
                                              )
                                              .state =
                                          null,
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    size: 18,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const Gap(8),
                        MuscleHeatmap(
                          scores: scores,
                          activeView: selectedView,
                          selectedRegionId: selectedRegionId,
                          onRegionTap: (region) =>
                              ref
                                  .read(selectedHeatmapRegionProvider.notifier)
                                  .state = region
                                  .regionId,
                        ),
                        const Gap(12),
                        const _HeatLegend(),
                        if (scores.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 12),
                            child: _HeatmapNoDataState(),
                          ),
                        if (selected != null) ...[
                          const Gap(12),
                          _SelectedRegionSummary(
                            region: selected,
                            score: scores[selected.groupId] ?? 0,
                            hasData: scores.containsKey(selected.groupId),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Gap(16),
                _SectionHeader(
                  title: '最近训练',
                  action: recent.isEmpty ? '开始记录' : '查看训练',
                ),
                const Gap(8),
                if (recent.isEmpty)
                  _EmptyState(
                    icon: Icons.fitness_center_outlined,
                    title: '还没有训练记录',
                    subtitle: '完成第一组训练后，热力图会自动更新。',
                    actionLabel: '进入训练',
                    onAction: () =>
                        ref.read(dashboardTabProvider.notifier).state = 1,
                  )
                else
                  ...recent
                      .take(3)
                      .map(
                        (session) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _WorkoutTile(session: session),
                        ),
                      ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.sessions,
    required this.totalVolume,
    required this.unit,
  });
  final List<WorkoutSession> sessions;
  final double totalVolume;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _MetricCard(
          label: '本周训练',
          value: '${sessions.length}',
          unit: '次',
          icon: Icons.local_fire_department_rounded,
          color: const Color(0xffff8f4a),
        ),
      ),
      const Gap(8),
      Expanded(
        child: _MetricCard(
          label: '完成总量',
          value: NumberFormat.compact().format(totalVolume),
          unit: unit.name,
          icon: Icons.monitor_weight_outlined,
          color: const Color(0xff73a8df),
        ),
      ),
    ],
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
  });
  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const Gap(10),
          Text(label, style: const TextStyle(color: Color(0xff9aa0b2))),
          const Gap(2),
          RichText(
            text: TextSpan(
              style: DefaultTextStyle.of(context).style,
              children: [
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: ' $unit',
                  style: const TextStyle(color: Color(0xff9aa0b2)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _HeatLegend extends StatelessWidget {
  const _HeatLegend();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Text('训练刺激', style: TextStyle(color: Color(0xff9aa0b2))),
      const Gap(8),
      Expanded(
        child: Container(
          height: 8,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: const LinearGradient(
              colors: [
                Color(0xff53677f),
                Color(0xff3d8eaa),
                Color(0xfff39a3d),
                Color(0xffffb52e),
                Color(0xffe92f2f),
              ],
            ),
          ),
        ),
      ),
      const Gap(8),
      const Text('高', style: TextStyle(color: Color(0xff9aa0b2))),
    ],
  );
}

class _HeatmapNoDataState extends StatelessWidget {
  const _HeatmapNoDataState();

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label: '所选日期范围内没有已完成训练，热力图显示为空',
    child: Text(
      '所选日期范围内没有已完成训练，调整日期后重试。',
      style: TextStyle(color: Color(0xff9aa0b2)),
    ),
  );
}

class _SelectedRegionSummary extends StatelessWidget {
  const _SelectedRegionSummary({
    required this.region,
    required this.score,
    required this.hasData,
  });
  final MuscleRegion region;
  final double score;
  final bool hasData;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xff202638),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.touch_app_outlined,
          size: 18,
          color: Color(0xffffb52e),
        ),
        const Gap(8),
        Expanded(
          child: Text(
            '${region.label} · ${region.side == MuscleSide.left
                ? '左侧'
                : region.side == MuscleSide.right
                ? '右侧'
                : '双侧'}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          hasData ? '${(score * 100).round()}%' : '暂无数据',
          style: const TextStyle(
            color: Color(0xffffb52e),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _WorkoutLogPage extends ConsumerStatefulWidget {
  const _WorkoutLogPage();

  @override
  ConsumerState<_WorkoutLogPage> createState() => _WorkoutLogPageState();
}

class _WorkoutLogPageState extends ConsumerState<_WorkoutLogPage> {
  DateTimeRange? _dateRange;
  String? _actionFilter;
  String? _muscleFilter;
  final Set<String> _dismissedSessionIds = <String>{};

  List<ExerciseTemplate> _orderedTemplates(
    List<ExerciseTemplate> templates,
    List<String> order,
  ) => orderExerciseTemplates(templates, order);

  void _clearFilters() {
    setState(() {
      _dateRange = null;
      _actionFilter = null;
      _muscleFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final sessionsState = ref.watch(workoutSessionsProvider);
    final sessions = sessionsState.valueOrNull ?? const <WorkoutSession>[];
    final visibleSessions = sessions
        .where((session) => !_dismissedSessionIds.contains(session.id))
        .toList(growable: false);
    final templates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final routineState = ref.watch(workoutRoutineTemplatesProvider);
    final routines =
        routineState.valueOrNull ?? const <WorkoutRoutineTemplate>[];
    final settingsOrder = ref
        .watch(appSettingsProvider)
        .valueOrNull
        ?.templateOrder;
    final orderedTemplates = _orderedTemplates(
      templates,
      settingsOrder ?? ref.watch(templateOrderProvider),
    );
    final activeActionFilter =
        orderedTemplates.any((template) => template.id == _actionFilter)
        ? _actionFilter
        : null;
    final muscles = uniqueNonEmptyIds(
      templates.expand((template) => template.targetMuscleIds),
    )..sort();
    final activeMuscleFilter = muscles.contains(_muscleFilter)
        ? _muscleFilter
        : null;
    final filtered = filterWorkoutSessions(
      sessions: visibleSessions,
      templates: templates,
      dateRange: _dateRange,
      actionId: activeActionFilter,
      muscleId: activeMuscleFilter,
    );
    final sorted = filtered..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final hasFilters =
        _dateRange != null ||
        activeActionFilter != null ||
        activeMuscleFilter != null;
    final isNarrowFilterLayout = MediaQuery.sizeOf(context).width < 600;
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            title: const Text('训练记录'),
            actions: [
              IconButton(
                tooltip: '直接开始训练',
                onPressed: () => _startDirectWorkout(context, ref, templates),
                icon: const Icon(Icons.play_arrow_rounded),
              ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            sliver: SliverToBoxAdapter(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '开始训练',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      const Text('直接选择动作，或从已固定的训练模板开始。'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () =>
                            _startDirectWorkout(context, ref, templates),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('直接添加动作'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: routines.isEmpty
                            ? null
                            : () =>
                                  _startRoutineWorkout(context, ref, routines),
                        icon: const Icon(Icons.push_pin_outlined),
                        label: Text(
                          routines.isEmpty
                              ? '使用模板（暂无固定模板）'
                              : '使用训练模板（${routines.length}）',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Card(
                child: ListTile(
                  leading: const Icon(Icons.fitness_center_rounded),
                  title: const Text('动作探索'),
                  subtitle: const Text('查看动作演示和训练要点'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ExerciseExplorerPage(),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            sliver: SliverToBoxAdapter(
              child: Card(
                child: ExpansionTile(
                  leading: const Icon(Icons.filter_list_rounded),
                  title: const Text('筛选训练记录'),
                  subtitle: Text(hasFilters ? '已应用筛选' : '按动作、部位或日期筛选'),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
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
                              ...orderedTemplates.map(
                                (template) => DropdownMenuItem<String?>(
                                  value: template.id,
                                  child: Text(
                                    localizedExerciseName(template.name),
                                  ),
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
                              ...muscles.map(
                                (muscle) => DropdownMenuItem<String?>(
                                  value: muscle,
                                  child: Text(localizedMuscleName(muscle)),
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
                                    const Duration(days: 1),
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
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (sessionsState.isLoading && sessions.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (sessionsState.hasError)
            SliverFillRemaining(
              child: _ErrorState(
                message: '训练记录加载失败',
                onRetry: () => ref.invalidate(workoutSessionsProvider),
              ),
            )
          else if (sorted.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              sliver: SliverToBoxAdapter(
                child: _EmptyState(
                  icon: Icons.calendar_month_outlined,
                  title: hasFilters ? '没有符合筛选的训练' : '训练历史为空',
                  subtitle: hasFilters
                      ? '调整日期、动作或肌群筛选后重试。'
                      : '开始训练后，完成的记录会保存在这里。',
                  actionLabel: hasFilters ? '清除筛选' : '开始训练',
                  onAction: hasFilters
                      ? _clearFilters
                      : () => _startDirectWorkout(context, ref, templates),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final session = sorted[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Dismissible(
                      key: ValueKey(session.id),
                      background: Container(
                        color: Colors.red.shade800,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete_outline),
                      ),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => _dismissSession(session.id),
                      child: _WorkoutTile(
                        session: session,
                        expanded: true,
                        onTap: () => _openWorkoutSession(context, ref, session),
                        onPin: session.isCompleted
                            ? () => _pinSessionAsRoutine(
                                context,
                                ref,
                                session,
                                templates,
                              )
                            : null,
                      ),
                    ),
                  );
                }, childCount: sorted.length),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _dismissSession(String id) async {
    if (mounted) {
      setState(() => _dismissedSessionIds.add(id));
    }
    await ref.read(workoutSessionsProvider.notifier).delete(id);
  }

  Future<void> _startDirectWorkout(
    BuildContext context,
    WidgetRef ref,
    List<ExerciseTemplate> savedExercises,
  ) async {
    final dataset = await ref.read(exerciseDatasetProvider.future);
    if (!context.mounted) return;
    final byId = <String, ExerciseTemplate>{
      for (final exercise in dataset) exercise.id: exercise,
      for (final exercise in savedExercises) exercise.id: exercise,
    };
    final selected = await Navigator.of(context)
        .push<List<WorkoutRoutineExercise>>(
          MaterialPageRoute(
            builder: (_) => WorkoutSetupPage(
              availableExercises: uniqueExerciseTemplatesById(byId.values),
              libraryExercises: uniqueExerciseTemplatesById(savedExercises),
              onRemoveLibraryExercise: (exercise) async {
                await ref
                    .read(exerciseTemplatesProvider.notifier)
                    .delete(exercise.id);
              },
            ),
          ),
        );
    if (selected == null || selected.isEmpty || !context.mounted) return;
    await _persistExerciseSnapshots(ref, selected);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ActiveWorkoutPage(exercises: selected)),
    );
  }

  Future<void> _openWorkoutSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final dataset = await ref.read(exerciseDatasetProvider.future);
    final saved = await _readExerciseTemplates(ref);
    if (!context.mounted) return;
    final byId = <String, ExerciseTemplate>{
      for (final exercise in dataset) exercise.id: exercise,
      for (final exercise in saved) exercise.id: exercise,
    };
    final ids = <String>[
      ...session.exerciseOrder,
      ...session.sets.map((set) => set.exerciseId),
    ];
    final uniqueIds = <String>[];
    for (final id in ids) {
      if (id.trim().isNotEmpty && !uniqueIds.contains(id)) uniqueIds.add(id);
    }
    final exercises = <WorkoutRoutineExercise>[];
    for (final id in uniqueIds) {
      final snapshot = byId[id];
      if (snapshot == null) continue;
      final sets = session.sets.where((set) => set.exerciseId == id).toList()
        ..sort((a, b) => a.setIndex.compareTo(b.setIndex));
      exercises.add(
        WorkoutRoutineExercise(
          exerciseSnapshot: snapshot,
          defaultSets: sets.isEmpty ? snapshot.defaultSets : sets.length,
          defaultReps: sets.isEmpty ? snapshot.defaultReps : sets.last.reps,
          defaultWeight: sets.isEmpty ? 0 : sets.last.weight,
        ),
      );
    }
    if (exercises.isEmpty) {
      await _showWorkoutEditor(context, ref, existing: session);
      return;
    }
    await _persistExerciseSnapshots(ref, exercises);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutPage(
          exercises: exercises,
          routineId: session.templateId,
          existingSession: session,
        ),
      ),
    );
  }

  Future<void> _startRoutineWorkout(
    BuildContext context,
    WidgetRef ref,
    List<WorkoutRoutineTemplate> routines,
  ) async {
    if (routines.isEmpty) return;
    final selectedRoutine = await showDialog<WorkoutRoutineTemplate>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('选择训练模板'),
        content: SizedBox(
          width: 460,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final routine in routines)
                ListTile(
                  title: Text(routine.name),
                  subtitle: Text('${routine.exercises.length} 个动作'),
                  onTap: () => Navigator.pop(dialogContext, routine),
                  trailing: IconButton(
                    tooltip: '删除训练模板',
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: dialogContext,
                        builder: (confirmContext) => AlertDialog(
                          title: const Text('删除训练模板？'),
                          content: Text('删除“${routine.name}”不会影响已完成的训练记录。'),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.pop(confirmContext, false),
                              child: const Text('取消'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(confirmContext, true),
                              child: const Text('删除'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true && dialogContext.mounted) {
                        await ref
                            .read(workoutRoutineTemplatesProvider.notifier)
                            .delete(routine.id);
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (selectedRoutine == null || !context.mounted) return;
    await _persistExerciseSnapshots(ref, selectedRoutine.exercises);
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ActiveWorkoutPage(
          exercises: selectedRoutine.exercises,
          routineId: selectedRoutine.id,
        ),
      ),
    );
  }

  Future<void> _persistExerciseSnapshots(
    WidgetRef ref,
    Iterable<WorkoutRoutineExercise> exercises,
  ) async {
    final repository = ref.read(exerciseTemplatesRepositoryProvider);
    final existing = {
      for (final exercise in await repository.list()) exercise.id,
    };
    for (final exercise in exercises) {
      final snapshot = exercise.exerciseSnapshot;
      if (existing.add(snapshot.id)) await repository.save(snapshot);
    }
    ref.invalidate(exerciseTemplatesProvider);
  }

  Future<void> _pinSessionAsRoutine(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
    List<ExerciseTemplate> templates,
  ) async {
    final byId = {
      for (final template in uniqueExerciseTemplatesById(templates))
        template.id: template,
    };
    final orderedIds = <String>[
      ...session.exerciseOrder,
      ...session.sets.map((set) => set.exerciseId),
    ];
    final ids = <String>[];
    for (final id in orderedIds) {
      if (id.trim().isNotEmpty && !ids.contains(id)) ids.add(id);
    }
    final exercises = <WorkoutRoutineExercise>[];
    for (final id in ids) {
      final snapshot = byId[id];
      final sets = session.sets.where((set) => set.exerciseId == id).toList();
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
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('找不到这次训练的动作资料，无法固定模板。')));
      return;
    }
    final name = await showDialog<String>(
      context: context,
      builder: (_) => RoutineNameDialog(
        title: '固定为训练模板',
        initialText:
            '训练 · ${DateFormat('MM月dd日').format(session.startedAt.toLocal())}',
        labelText: '模板名称',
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
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已固定为训练模板。')));
  }
}

class _WorkoutTile extends StatelessWidget {
  const _WorkoutTile({
    required this.session,
    this.expanded = false,
    this.onTap,
    this.onPin,
  });
  final WorkoutSession session;
  final bool expanded;
  final VoidCallback? onTap;
  final VoidCallback? onPin;
  @override
  Widget build(BuildContext context) {
    final settings =
        ProviderScope.containerOf(context)
            .read(appSettingsProvider)
            .valueOrNull ??
        AppSettings.defaults;
    final displayVolume = settings.weightUnit == WeightUnit.lb
        ? session.totalVolume * 2.2046226218
        : session.totalVolume;
    final statusLabel = session.isCompleted
        ? '已完成'
        : session.isPaused
        ? '已暂停'
        : '进行中';
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xffff8f4a).withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.fitness_center_rounded,
                  color: Color(0xffffa463),
                ),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('MM月dd日 · HH:mm')
                          .format(session.startedAt.toLocal()),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Gap(3),
                    Text(
                      '${session.sets.length} 组 · ${displayVolume.toStringAsFixed(0)} ${settings.weightUnit.name} · $statusLabel',
                      style: const TextStyle(color: Color(0xff9aa0b2)),
                    ),
                    if (expanded && session.notes?.isNotEmpty == true)
                      Text(
                        session.notes!,
                        style: const TextStyle(color: Color(0xffc9ceda)),
                      ),
                  ],
                ),
              ),
              if (onPin != null)
                IconButton(
                  tooltip: '固定为训练模板',
                  onPressed: onPin,
                  icon: const Icon(Icons.push_pin_outlined),
                ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xff8f95a8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryPage extends ConsumerStatefulWidget {
  const _HistoryPage();

  @override
  ConsumerState<_HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<_HistoryPage> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '历史',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (_section == 1)
                  IconButton(
                    tooltip: '记录体重',
                    onPressed: () => _showMetricEditor(context, ref),
                    icon: const Icon(Icons.add_rounded),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.calendar_month_outlined),
                  label: Text('日历'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.bar_chart_rounded),
                  label: Text('统计'),
                ),
              ],
              selected: {_section},
              onSelectionChanged: (selection) =>
                  setState(() => _section = selection.first),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _section,
              children: const [_HistoryCalendarPage(), _TrendsPage()],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCalendarPage extends ConsumerStatefulWidget {
  const _HistoryCalendarPage();

  @override
  ConsumerState<_HistoryCalendarPage> createState() =>
      _HistoryCalendarPageState();
}

class _HistoryCalendarPageState extends ConsumerState<_HistoryCalendarPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDay = DateTime.now();

  void _changeMonth(int amount) {
    setState(() {
      _month = DateTime(_month.year, _month.month + amount);
      _selectedDay = DateTime(_month.year, _month.month);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionsState = ref.watch(workoutSessionsProvider);
    final sessions = sessionsState.valueOrNull ?? const <WorkoutSession>[];
    final datasetState = ref.watch(exerciseDatasetProvider);
    final dataset = datasetState.valueOrNull ?? const <ExerciseTemplate>[];
    final saved =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final exercises = <String, ExerciseTemplate>{
      for (final exercise in dataset) exercise.id: exercise,
      for (final exercise in saved) exercise.id: exercise,
    };
    final sessionsByDay = <DateTime, List<WorkoutSession>>{};
    for (final session in sessions.where((item) => item.sets.isNotEmpty)) {
      final local = session.startedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      sessionsByDay.putIfAbsent(day, () => []).add(session);
    }
    for (final daySessions in sessionsByDay.values) {
      daySessions.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    }

    final selectedDay = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
    );
    final selectedSessions = sessionsByDay[selectedDay] ?? const [];
    final firstDay = DateTime(_month.year, _month.month);
    final offset = firstDay.weekday % 7;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final cellCount = ((offset + daysInMonth + 6) ~/ 7) * 7;
    final now = DateTime.now();
    final canGoForward =
        _month.year < now.year ||
        (_month.year == now.year && _month.month < now.month);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          sliver: SliverToBoxAdapter(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            DateFormat('yyyy年M月').format(_month),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: '上个月',
                          onPressed: () => _changeMonth(-1),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        IconButton(
                          tooltip: '下个月',
                          onPressed: canGoForward
                              ? () => _changeMonth(1)
                              : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final weekday in [
                          '日',
                          '一',
                          '二',
                          '三',
                          '四',
                          '五',
                          '六',
                        ])
                          Expanded(
                            child: Center(
                              child: Text(
                                '周$weekday',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 11,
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
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisExtent: 62,
                            mainAxisSpacing: 4,
                            crossAxisSpacing: 4,
                          ),
                      itemBuilder: (context, index) {
                        final date = firstDay
                            .subtract(Duration(days: offset))
                            .add(Duration(days: index));
                        final day = DateTime(date.year, date.month, date.day);
                        final daySessions = sessionsByDay[day] ?? const [];
                        final parts =
                            daySessions
                                .expand(
                                  (session) =>
                                      _sessionBodyParts(session, exercises),
                                )
                                .toSet()
                                .toList()
                              ..sort();
                        final inMonth =
                            date.month == _month.month &&
                            date.year == _month.year;
                        final selected = day == selectedDay;

                        return Semantics(
                          button: true,
                          selected: selected,
                          label: [
                            DateFormat('yyyy年MM月dd日').format(date),
                            if (daySessions.isNotEmpty) '训练 ${parts.join('、')}',
                          ].join('，'),
                          child: Material(
                            color: selected
                                ? Theme.of(context).colorScheme.primaryContainer
                                      .withValues(alpha: .28)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () {
                                setState(() {
                                  _selectedDay = day;
                                  if (!inMonth) {
                                    _month = DateTime(day.year, day.month);
                                  }
                                });
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: selected
                                        ? Theme.of(context).colorScheme.primary
                                        : daySessions.isNotEmpty
                                        ? Theme.of(context).colorScheme.primary
                                              .withValues(alpha: .42)
                                        : Theme.of(context)
                                              .colorScheme
                                              .outlineVariant
                                              .withValues(alpha: .35),
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '${date.day}',
                                      style: TextStyle(
                                        color: inMonth
                                            ? null
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant
                                                  .withValues(alpha: .42),
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (daySessions.isNotEmpty) ...[
                                      const Icon(
                                        Icons.fitness_center_rounded,
                                        size: 13,
                                      ),
                                      Text(
                                        parts.isEmpty ? '训练' : parts.first,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 9),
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
              ),
            ),
          ),
        ),
        if (datasetState.hasError)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _ErrorState(
                message: '动作资料加载失败，训练部位暂不可用',
                onRetry: () => ref.invalidate(exerciseDatasetProvider),
              ),
            ),
          ),
        if (sessionsState.isLoading && sessions.isEmpty)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (sessionsState.hasError)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _ErrorState(
                message: '训练记录加载失败',
                onRetry: () => ref.invalidate(workoutSessionsProvider),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${DateFormat('M月d日').format(selectedDay)}训练记录',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (selectedSessions.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: Text('这一天暂无训练记录')),
                  )
                else
                  ...selectedSessions.map((session) {
                    final parts = _sessionBodyParts(session, exercises);
                    final status = session.isCompleted
                        ? '已完成'
                        : session.isPaused
                        ? '已暂停'
                        : '进行中';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.fitness_center_rounded),
                        title: Text(
                          '${DateFormat('HH:mm').format(session.startedAt.toLocal())} · $status',
                        ),
                        subtitle: Text(
                          '${parts.isEmpty ? '未识别部位' : parts.join(' · ')} · ${session.sets.length} 组',
                        ),
                      ),
                    );
                  }),
              ]),
            ),
          ),
      ],
    );
  }
}

List<String> _sessionBodyParts(
  WorkoutSession session,
  Map<String, ExerciseTemplate> exercises,
) {
  final labels = <String>{};
  for (final set in session.sets) {
    final exercise = exercises[set.exerciseId];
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

class _TrendsPage extends ConsumerWidget {
  const _TrendsPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics =
        ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final templates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final volumeMultiplier = settings.weightUnit == WeightUnit.lb
        ? 2.2046226218
        : 1.0;
    final weights =
        metrics.where((metric) => metric.type == BodyMetricType.weight).toList()
          ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final spots = [
      for (var i = 0; i < weights.length; i++)
        FlSpot(i.toDouble(), weights[i].value * volumeMultiplier),
    ];
    final maxY = weights.isEmpty
        ? 100.0
        : weights
                  .map((metric) => metric.value * volumeMultiplier)
                  .reduce(mathMax) +
              5;
    final minY = weights.isEmpty
        ? 0.0
        : (weights
                      .map((metric) => metric.value * volumeMultiplier)
                      .reduce(mathMin) -
                  5)
              .clamp(0, double.infinity);
    final records = personalRecordsByExercise(sessions);
    final templateNames = {
      for (final template in templates)
        template.id: localizedExerciseName(template.name),
    };
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '体重趋势',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Gap(14),
                      if (weights.isEmpty)
                        const _ChartEmpty()
                      else
                        SizedBox(
                          height: 220,
                          child: LineChart(
                            LineChartData(
                              minY: minY.toDouble(),
                              maxY: maxY,
                              gridData: const FlGridData(show: false),
                              titlesData: const FlTitlesData(
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 32,
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                topTitles: AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                              ),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: spots,
                                  isCurved: true,
                                  color: const Color(0xffff8f4a),
                                  barWidth: 3,
                                  dotData: const FlDotData(show: true),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: const Color(0xffff8f4a)
                                        .withValues(alpha: .12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const Gap(12),
                      Text(
                        weights.isEmpty
                            ? '输入体重后会在这里显示趋势。'
                            : '最近：${(weights.last.value * volumeMultiplier).toStringAsFixed(1)} ${settings.weightUnit.name}',
                        style: const TextStyle(color: Color(0xff9aa0b2)),
                      ),
                    ],
                  ),
                ),
              ),
              const Gap(12),
              _StatRow(
                label: '累计训练量',
                value:
                    '${(totalCompletedVolume(sessions) * volumeMultiplier).toStringAsFixed(0)} ${settings.weightUnit.name}',
              ),
              _StatRow(label: '完成训练', value: '${sessions.length} 次'),
              const Gap(12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '个人纪录（PR）',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Gap(8),
                      if (records.isEmpty)
                        const Text(
                          '完成训练组后会在这里显示每个动作的最高重量。',
                          semanticsLabel: '暂无个人纪录，完成训练组后显示最高重量',
                          style: TextStyle(color: Color(0xff9aa0b2)),
                        )
                      else
                        for (final entry in records.entries)
                          _StatRow(
                            label: templateNames[entry.key] ?? entry.key,
                            value:
                                '${(entry.value * volumeMultiplier).toStringAsFixed(1)} ${settings.weightUnit.name}',
                          ),
                    ],
                  ),
                ),
              ),
              _StatRow(label: '身体数据', value: '${metrics.length} 条'),
              if (weights.isNotEmpty) ...[
                const Gap(12),
                Card(
                  child: Column(
                    children: [
                      const ListTile(
                        title: Text('最近体重记录'),
                        subtitle: Text('点按记录可编辑或删除'),
                      ),
                      for (final metric in weights.reversed.take(5))
                        ListTile(
                          dense: true,
                          title: Text(
                            '${(metric.value * volumeMultiplier).toStringAsFixed(1)} ${settings.weightUnit.name}',
                          ),
                          subtitle: Text(
                            DateFormat('yyyy年MM月dd日')
                                .format(metric.measuredAt.toLocal()),
                          ),
                          onTap: () =>
                              _showMetricEditor(context, ref, existing: metric),
                        ),
                    ],
                  ),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

double mathMin(double a, double b) => a < b ? a : b;
double mathMax(double a, double b) => a > b ? a : b;

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(label),
    trailing: Text(
      value,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        color: Color(0xffffb36f),
      ),
    ),
  );
}

class _ChartEmpty extends StatelessWidget {
  const _ChartEmpty();
  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 150,
    child: Center(
      child: Text('暂无体重数据', style: TextStyle(color: Color(0xff9aa0b2))),
    ),
  );
}

class _SettingsPage extends ConsumerWidget {
  const _SettingsPage();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          const SliverAppBar(pinned: true, title: Text('设置')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('重量单位'),
                        subtitle: const Text('内部重量统一按 kg 保存，热力分数不受单位切换影响'),
                        trailing: SegmentedButton<WeightUnit>(
                          segments: const [
                            ButtonSegment(
                              value: WeightUnit.kg,
                              label: Text('kg'),
                            ),
                            ButtonSegment(
                              value: WeightUnit.lb,
                              label: Text('lb'),
                            ),
                          ],
                          selected: {settings.weightUnit},
                          onSelectionChanged: (selection) async {
                            final saved = await ref
                                .read(appSettingsProvider.notifier)
                                .setWeightUnit(settings, selection.first.name);
                            if (!saved && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('单位设置保存失败，当前页面仍可继续使用。'),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('训练提醒'),
                        subtitle: Text(
                          settings.remindersEnabled
                              ? '已开启每日非精确提醒'
                              : '关闭时仍可正常记录训练',
                        ),
                        value: settings.remindersEnabled,
                        onChanged: (value) async {
                          final service = ref.read(notificationServiceProvider);
                          if (!value) {
                            final cancelled = await service
                                .cancelWorkoutReminder();
                            final saved = await ref
                                .read(appSettingsProvider.notifier)
                                .setReminderEnabled(settings, false);
                            if (context.mounted && (!cancelled || !saved)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('提醒已关闭；通知服务未完全响应，但训练记录不受影响。'),
                                ),
                              );
                            }
                            return;
                          }
                          final granted = await service.requestPermission();
                          if (!context.mounted) return;
                          if (!granted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('通知权限未开启，训练记录仍可正常使用。'),
                              ),
                            );
                            return;
                          }
                          final scheduled = await service
                              .scheduleDailyWorkoutReminder();
                          final saved =
                              scheduled &&
                              await ref
                                  .read(appSettingsProvider.notifier)
                                  .setReminderEnabled(settings, true);
                          if (context.mounted && (!scheduled || !saved)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('通知服务不可用，训练记录仍可正常使用。'),
                              ),
                            );
                          } else if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('每日提醒已开启。')),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.data_object_rounded),
                        title: const Text('导出 JSON 备份'),
                        subtitle: const Text('可往返解析的完整本地数据'),
                        onTap: () => _exportData(context, ref, asCsv: false),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.table_chart_outlined),
                        title: const Text('导出 CSV'),
                        subtitle: const Text('适合查看训练组明细'),
                        onTap: () => _exportData(context, ref, asCsv: true),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.file_open_outlined),
                        title: const Text('导入 JSON 备份'),
                        subtitle: const Text('校验版本后替换本机记录（失败自动回滚）'),
                        onTap: () => _importJson(context, ref),
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                const Text(
                  '训练记录保存在本机。通知权限或分享能力不可用时，核心记录和导出预览仍可继续。',
                  style: TextStyle(color: Color(0xff8f95a8), fontSize: 12),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action});
  final String title;
  final String action;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      Text(
        action,
        style: const TextStyle(color: Color(0xffffa463), fontSize: 12),
      ),
    ],
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xff9aa0b2), size: 28),
          const Gap(10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const Gap(5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xff9aa0b2)),
          ),
          const Gap(14),
          FilledButton.tonalIcon(
            onPressed: onAction,
            icon: const Icon(Icons.add_rounded),
            label: Text(actionLabel),
          ),
        ],
      ),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          color: Color(0xffff8f4a),
          size: 30,
        ),
        const Gap(8),
        Text(message),
        const Gap(10),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('重试'),
        ),
      ],
    ),
  );
}

Future<void> _showTemplateEditor(
  BuildContext context,
  WidgetRef ref, {
  ExerciseTemplate? existing,
}) async {
  final name = TextEditingController(text: existing?.name ?? '');
  final sets = TextEditingController(text: '${existing?.defaultSets ?? 3}');
  final reps = TextEditingController(text: '${existing?.defaultReps ?? 10}');
  final equipment = TextEditingController(text: existing?.equipment ?? '');
  var category = normalizeExerciseCategory(existing?.category);
  final selectedMuscles = <String>{
    ...uniqueNonEmptyIds(existing?.targetMuscleIds ?? const ['pectorals']),
  };
  if (selectedMuscles.isEmpty) selectedMuscles.add('pectorals');
  final result = await showDialog<ExerciseTemplate>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(existing == null ? '添加动作模板' : '编辑动作模板'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: '动作名称'),
              ),
              const Gap(10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: sets,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: '目标组数'),
                    ),
                  ),
                  const Gap(10),
                  Expanded(
                    child: TextField(
                      controller: reps,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: '目标次数'),
                    ),
                  ),
                ],
              ),
              const Gap(10),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: '训练分类'),
                items: const [
                  DropdownMenuItem(value: 'strength', child: Text('力量')),
                  DropdownMenuItem(value: 'cardio', child: Text('有氧')),
                  DropdownMenuItem(value: 'mobility', child: Text('活动度')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => category = value);
                },
              ),
              const Gap(10),
              TextField(
                controller: equipment,
                decoration: const InputDecoration(labelText: '器械（可选）'),
              ),
              const Gap(10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '目标肌群',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              Wrap(
                spacing: 6,
                children:
                    [
                          'pectorals',
                          'deltoids',
                          'biceps',
                          'triceps',
                          'abs',
                          'lats',
                          'glutes',
                          'quadriceps',
                          'hamstrings',
                          'calves',
                        ]
                        .map(
                          (muscle) => FilterChip(
                            label: Text(muscle),
                            selected: selectedMuscles.contains(muscle),
                            onSelected: (value) => setState(
                              () => value
                                  ? selectedMuscles.add(muscle)
                                  : selectedMuscles.remove(muscle),
                            ),
                          ),
                        )
                        .toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final parsedSets = int.tryParse(sets.text) ?? 0;
              final parsedReps = int.tryParse(reps.text) ?? 0;
              if (name.text.trim().isEmpty ||
                  parsedSets <= 0 ||
                  parsedReps <= 0 ||
                  selectedMuscles.isEmpty) {
                return;
              }
              final now = DateTime.now().toUtc();
              Navigator.pop(
                context,
                existing?.copyWith(
                      name: name.text.trim(),
                      category: category,
                      equipment: equipment.text.trim().isEmpty
                          ? null
                          : equipment.text.trim(),
                      targetMuscleIds: selectedMuscles.toList(),
                      defaultSets: parsedSets,
                      defaultReps: parsedReps,
                      updatedAt: now,
                    ) ??
                    ExerciseTemplate(
                      id: const Uuid().v4(),
                      name: name.text.trim(),
                      category: category,
                      equipment: equipment.text.trim().isEmpty
                          ? null
                          : equipment.text.trim(),
                      targetMuscleIds: selectedMuscles.toList(),
                      defaultSets: parsedSets,
                      defaultReps: parsedReps,
                      createdAt: now,
                      updatedAt: now,
                    ),
              );
            },
            child: const Text('保存'),
          ),
        ],
      ),
    ),
  );
  if (result != null && context.mounted) {
    await ref.read(exerciseTemplatesProvider.notifier).save(result);
  }
}

Future<List<ExerciseTemplate>> _readExerciseTemplates(WidgetRef ref) async {
  final current = ref.read(exerciseTemplatesProvider).valueOrNull;
  if (current != null) return current;
  return ref.read(exerciseTemplatesProvider.future);
}

class _WorkoutSetDraft {
  _WorkoutSetDraft({
    required this.id,
    required int reps,
    required double weight,
    double? rpe,
    String? note,
    required this.completed,
  }) : unit = WeightUnit.kg,
       reps = TextEditingController(text: '$reps'),
       weight = TextEditingController(text: '$weight'),
       rpe = TextEditingController(text: rpe?.toString() ?? ''),
       note = TextEditingController(text: note ?? '');

  factory _WorkoutSetDraft.fromSet(ExerciseSet set, WeightUnit displayUnit) {
    final draft = _WorkoutSetDraft(
      id: set.id,
      reps: set.reps,
      weight: displayUnit == WeightUnit.lb
          ? set.weight * 2.2046226218
          : set.weight,
      rpe: set.rpe,
      note: set.note,
      completed: set.completed,
    );
    draft.unit = displayUnit;
    return draft;
  }

  final String id;
  final TextEditingController reps;
  final TextEditingController weight;
  final TextEditingController rpe;
  final TextEditingController note;
  bool completed;
  WeightUnit unit;

  void dispose() {
    reps.dispose();
    weight.dispose();
    rpe.dispose();
    note.dispose();
  }
}

Future<void> _showWorkoutEditor(
  BuildContext context,
  WidgetRef ref, {
  WorkoutSession? existing,
}) async {
  final templates = uniqueExerciseTemplatesById(
    await _readExerciseTemplates(ref),
  );
  if (!context.mounted) return;
  if (templates.isEmpty) {
    await _showTemplateEditor(context, ref);
    return;
  }
  final selectedTemplateId =
      existing?.templateId ??
      (existing?.sets.isNotEmpty == true
          ? existing!.sets.first.exerciseId
          : null);
  var selected = templates.firstWhere(
    (template) => template.id == selectedTemplateId,
    orElse: () => templates.first,
  );
  final settings =
      ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
  final displayUnit = settings.weightUnit;
  double toDisplay(double kg) =>
      displayUnit == WeightUnit.lb ? kg * 2.2046226218 : kg;
  double toKg(double value) =>
      displayUnit == WeightUnit.lb ? value / 2.2046226218 : value;
  final drafts = existing?.sets.isNotEmpty == true
      ? existing!.sets
            .map((set) => _WorkoutSetDraft.fromSet(set, displayUnit))
            .toList()
      : [
          for (var i = 0; i < selected.defaultSets; i++)
            _WorkoutSetDraft(
              id: const Uuid().v4(),
              reps: selected.defaultReps,
              weight: toDisplay(20),
              note: null,
              completed: true,
            ),
        ];
  final notes = TextEditingController(text: existing?.notes ?? '');
  for (final draft in drafts) {
    draft.unit = displayUnit;
  }
  final result = await showDialog<WorkoutSession>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(existing == null ? '记录训练' : '编辑训练'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected.id,
                  decoration: const InputDecoration(labelText: '动作'),
                  items: [
                    for (final template in templates)
                      DropdownMenuItem<String>(
                        value: template.id,
                        child: Text(localizedExerciseName(template.name)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(
                        () => selected = templates.firstWhere(
                          (template) => template.id == value,
                        ),
                      );
                    }
                  },
                ),
                const Gap(8),
                for (var index = 0; index < drafts.length; index++)
                  _SetDraftEditor(
                    key: ValueKey(drafts[index].id),
                    index: index,
                    draft: drafts[index],
                    onChanged: () => setState(() {}),
                    onRemove: drafts.length <= 1
                        ? null
                        : () => setState(() => drafts.removeAt(index)),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(
                      () => drafts.add(
                        _WorkoutSetDraft(
                          id: const Uuid().v4(),
                          reps: selected.defaultReps,
                          weight: toDisplay(20),
                          note: null,
                          completed: true,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('添加一组'),
                  ),
                ),
                TextField(
                  controller: notes,
                  decoration: const InputDecoration(labelText: '备注（可选）'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final parsedSets = <ExerciseSet>[];
              for (var index = 0; index < drafts.length; index++) {
                final draft = drafts[index];
                final parsedReps = int.tryParse(draft.reps.text) ?? 0;
                final parsedWeight = double.tryParse(draft.weight.text) ?? -1;
                final parsedRpe = draft.rpe.text.trim().isEmpty
                    ? null
                    : double.tryParse(draft.rpe.text);
                if (parsedReps <= 0 ||
                    parsedWeight < 0 ||
                    (parsedRpe != null && (parsedRpe < 0 || parsedRpe > 10))) {
                  return;
                }
                parsedSets.add(
                  ExerciseSet(
                    id: draft.id,
                    exerciseId: selected.id,
                    setIndex: index,
                    reps: parsedReps,
                    weight: toKg(parsedWeight),
                    unit: displayUnit,
                    rpe: parsedRpe,
                    note: draft.note.text.trim().isEmpty
                        ? null
                        : draft.note.text.trim(),
                    completed: draft.completed,
                  ),
                );
              }
              final now = DateTime.now().toUtc();
              Navigator.pop(
                context,
                WorkoutSession(
                  id: existing?.id ?? const Uuid().v4(),
                  startedAt:
                      existing?.startedAt ??
                      now.subtract(const Duration(minutes: 35)),
                  endedAt: now,
                  templateId: selected.id,
                  notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
                  sets: parsedSets,
                ),
              );
            },
            child: const Text('保存'),
          ),
        ],
      ),
    ),
  );
  for (final draft in drafts) {
    draft.dispose();
  }
  notes.dispose();
  if (result != null && context.mounted) {
    await ref.read(workoutSessionsProvider.notifier).save(result);
  }
}

class _SetDraftEditor extends StatelessWidget {
  const _SetDraftEditor({
    super.key,
    required this.index,
    required this.draft,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final _WorkoutSetDraft draft;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 8),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '第 ${index + 1} 组',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Checkbox(
                value: draft.completed,
                onChanged: (value) {
                  draft.completed = value ?? false;
                  onChanged();
                },
              ),
              const Text('完成'),
              if (onRemove != null)
                IconButton(
                  tooltip: '删除这一组',
                  onPressed: onRemove,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: draft.reps,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: '次数'),
                ),
              ),
              const Gap(8),
              Expanded(
                child: TextField(
                  controller: draft.weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '重量（${draft.unit.name}）',
                  ),
                ),
              ),
              const Gap(8),
              Expanded(
                child: TextField(
                  controller: draft.rpe,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'RPE'),
                ),
              ),
            ],
          ),
          TextField(
            controller: draft.note,
            decoration: const InputDecoration(labelText: '组备注（可选）'),
            textInputAction: TextInputAction.next,
          ),
        ],
      ),
    ),
  );
}

Future<void> _showMetricEditor(
  BuildContext context,
  WidgetRef ref, {
  BodyMetric? existing,
}) async {
  final settings =
      ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
  final displayValue = existing == null
      ? null
      : (settings.weightUnit == WeightUnit.lb
            ? existing.value * 2.2046226218
            : existing.value);
  final value = TextEditingController(
    text: displayValue?.toStringAsFixed(1) ?? '',
  );
  final result = await showDialog<BodyMetric>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(existing == null ? '记录体重' : '编辑体重'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: value,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: '体重（${settings.weightUnit.name}）',
            ),
          ),
          if (existing != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () =>
                    Navigator.pop(context, existing.copyWith(value: -1)),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('删除记录'),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () {
            final parsed = double.tryParse(value.text);
            if (parsed == null || parsed <= 0 || parsed > 500) return;
            final unit = settings.weightUnit;
            Navigator.pop(
              context,
              BodyMetric(
                id: existing?.id ?? const Uuid().v4(),
                measuredAt: existing?.measuredAt ?? DateTime.now().toUtc(),
                type: BodyMetricType.weight,
                value: unit == WeightUnit.lb ? parsed / 2.2046226218 : parsed,
                unit: 'kg',
              ),
            );
          },
          child: const Text('保存'),
        ),
      ],
    ),
  );
  if (result != null && context.mounted) {
    if (result.value < 0) {
      await ref.read(bodyMetricsProvider.notifier).delete(result.id);
    } else {
      await ref.read(bodyMetricsProvider.notifier).save(result);
    }
  }
}

Future<void> _exportData(
  BuildContext context,
  WidgetRef ref, {
  required bool asCsv,
}) async {
  final templates =
      ref.read(exerciseTemplatesProvider).valueOrNull ??
      const <ExerciseTemplate>[];
  final sessions =
      ref.read(workoutSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final metrics =
      ref.read(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
  final routines =
      ref.read(workoutRoutineTemplatesProvider).valueOrNull ??
      const <WorkoutRoutineTemplate>[];
  final settings =
      ref.read(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
  final content = asCsv
      ? BackupCodec.workoutsCsv(sessions)
      : BackupCodec.encodeJson(
          BackupCodec.createBundle(
            templates: templates,
            sessions: sessions,
            metrics: metrics,
            workoutRoutineTemplates: routines,
            settings: settings.toJson(),
          ),
        );
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(asCsv ? 'CSV 导出预览' : 'JSON 备份预览'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: SelectableText(content, style: const TextStyle(fontSize: 11)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: () async {
            final status = await ref
                .read(platformExportServiceProvider)
                .shareText(
                  fileName: asCsv
                      ? 'workout-export.csv'
                      : 'fitness-backup.json',
                  content: content,
                  mimeType: asCsv ? 'text/csv' : 'application/json',
                );
            if (!context.mounted) return;
            final message = switch (status) {
              PlatformExportStatus.shared => '分享面板已打开，取消分享不会修改本地数据。',
              PlatformExportStatus.unavailable => '当前平台不支持系统分享，请使用复制预览。',
              PlatformExportStatus.failed => '系统分享失败，请使用复制预览。',
            };
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(message)));
          },
          icon: const Icon(Icons.share_rounded),
          label: const Text('分享'),
        ),
        FilledButton.icon(
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: content));
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('已复制导出内容')));
              }
            } on Object {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('复制失败，导出内容仍可手动选择。')),
                );
              }
            }
          },
          icon: const Icon(Icons.copy_rounded),
          label: const Text('复制'),
        ),
      ],
    ),
  );
}

Future<void> _importJson(BuildContext context, WidgetRef ref) async {
  final input = TextEditingController();
  final source = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('导入 JSON 备份'),
      content: SizedBox(
        width: 520,
        child: TextField(
          controller: input,
          autofocus: true,
          minLines: 8,
          maxLines: 16,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            hintText: '粘贴由本应用导出的 JSON 内容',
            border: OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, input.text),
          child: const Text('校验并导入'),
        ),
      ],
    ),
  );
  input.dispose();
  if (source == null || source.trim().isEmpty || !context.mounted) return;
  try {
    final bundle = BackupCodec.decodeJson(source);
    var settingsRestored = true;
    if (bundle.settings.isNotEmpty) {
      settingsRestored = await ref
          .read(appSettingsProvider.notifier)
          .restore(AppSettings.fromJson(bundle.settings));
    }
    await ref
        .read(fitnessRepositoriesProvider)
        .replaceBackup(
          templates: bundle.exerciseTemplates,
          sessions: bundle.workoutSessions,
          metrics: bundle.bodyMetrics,
          workoutRoutineTemplates: bundle.workoutRoutineTemplates,
        );
    ref.invalidate(exerciseTemplatesProvider);
    ref.invalidate(workoutSessionsProvider);
    ref.invalidate(workoutRoutineTemplatesProvider);
    ref.invalidate(bodyMetricsProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            settingsRestored
                ? '已导入 ${bundle.exerciseTemplates.length} 个动作、${bundle.workoutSessions.length} 次训练、${bundle.workoutRoutineTemplates.length} 个训练模板和 ${bundle.bodyMetrics.length} 条身体数据。'
                : '数据已导入，但设置写入失败；请检查权限后重试。',
          ),
        ),
      );
    }
  } on Object catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '导入失败：${error is FormatException ? error.message : '格式不可用'}',
          ),
        ),
      );
    }
  }
}
