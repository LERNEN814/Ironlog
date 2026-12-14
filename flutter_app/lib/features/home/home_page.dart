import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/body_metric.dart';
import '../../core/models/domain_enums.dart';
import '../../core/models/exercise_template.dart';
import '../../core/models/workout_routine_template.dart';
import '../../core/models/workout_session.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/providers/settings_providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/ui/glass/glass_card.dart';
import '../../core/ui/glass/glass_sheet.dart';
import '../../core/ui/glass/iron_glass_surface.dart';
import '../../core/ui/motion/entrance.dart';
import '../../core/ui/motion/rolling_text.dart';
import '../../core/ui/motion/spring_page_route.dart';
import '../exercises/data/exercise_dataset_loader.dart';
import '../exercises/presentation/exercise_localization.dart';
import '../heatmap/application/muscle_load_aggregator.dart';
import '../heatmap/domain/muscle_region.dart';
import '../heatmap/presentation/widgets/muscle_heatmap.dart';
import '../settings/about_author_page.dart';
import '../workout/application/rest_timer_controller.dart';
import 'widgets/quick_start_strip.dart';
import 'widgets/recent_summary_cards.dart';

enum _HeatmapWindow { days7, days14, days30, custom }

/// Home heatmap hub displaying interactive front/back muscle load, quick-start
/// workout actions, and recent training/weight summaries.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({
    super.key,
    required this.onExploreMuscle,
    this.onStartFreeWorkout,
    this.onResumePausedSession,
    this.onStartRoutine,
    this.onOpenBodyWeightAnalytics,
    this.onOpenSettings,
  });

  final ValueChanged<String> onExploreMuscle;
  final VoidCallback? onStartFreeWorkout;
  final ValueChanged<WorkoutSession>? onResumePausedSession;
  final ValueChanged<WorkoutRoutineTemplate>? onStartRoutine;
  final VoidCallback? onOpenBodyWeightAnalytics;
  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  _HeatmapWindow _window = _HeatmapWindow.days7;
  DateTimeRange? _customRange;
  MuscleView _activeView = MuscleView.front;
  MuscleRegion? _selectedRegion;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final routines =
        ref.watch(workoutRoutineTemplatesProvider).valueOrNull ??
        const <WorkoutRoutineTemplate>[];
    final savedTemplates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final datasetTemplates =
        ref.watch(exerciseDatasetProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final metrics =
        ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];

    final templatesById = <String, ExerciseTemplate>{
      for (final template in datasetTemplates) template.id: template,
      for (final template in savedTemplates) template.id: template,
    };
    final allTemplates = templatesById.values.toList(growable: false);

    final now = DateTime.now();
    final weekStart = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    final weekSessions = sessions
        .where(
          (session) =>
              session.isCompleted &&
              !session.startedAt.toLocal().isBefore(weekStart),
        )
        .toList(growable: false);

    final range = _resolveRange(now);
    final scores = aggregateMuscleScores(
      sessions: sessions,
      templates: allTemplates,
      rangeStart: range.start,
      rangeEnd: range.end,
    );

    final pausedSession = sessions
        .where((session) => session.isPaused)
        .toList(growable: false)
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    final completedSessions = sessions
        .where((session) => session.isCompleted)
        .toList(growable: false)
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    final weightMetrics = metrics
        .where((metric) => metric.type == BodyMetricType.weight)
        .toList(growable: false);

    final selectedRegion = _selectedRegion;
    final selectedScore = selectedRegion == null
        ? 0.0
        : (scores[selectedRegion.groupId] ?? 0.0);
    final selectedSetsCount = selectedRegion == null
        ? 0
        : _countStimulatedSets(
            sessions: sessions,
            templatesById: templatesById,
            muscleGroupId: selectedRegion.groupId,
            rangeStart: range.start,
            rangeEnd: range.end,
          );

    final isRestActive = ref.watch(
      restTimerProvider.select((state) => state.isActive),
    );

    return SafeArea(
      bottom: false,
      child: RiseScope(
        id: 'ironlog-home',
        child: CustomScrollView(
          key: const PageStorageKey('home-scroll'),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  riseAll([
                    _TopBar(
                      weekWorkoutCount: weekSessions.length,
                      colors: colors,
                      onOpenAboutAuthor: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).push<void>(
                          SpringPageRoute<void>(
                            builder: (_) => const AboutAuthorPage(),
                          ),
                        );
                      },
                      onOpenSettings: () {
                        if (widget.onOpenSettings != null) {
                          widget.onOpenSettings!();
                        } else {
                          _openSettingsPlaceholder(context, colors);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    _HeatmapHeroCard(
                      colors: colors,
                      window: _window,
                      customRange: _customRange,
                      activeView: _activeView,
                      scores: scores,
                      bodyArtSex: settings.bodyArtSex,
                      heatmapTone: settings.heatmapTone,
                      selectedRegion: selectedRegion,
                      selectedScore: selectedScore,
                      selectedSetsCount: selectedSetsCount,
                      onSelectWindow: (window) =>
                          _handleWindowTap(context, window),
                      onChangeView: (view) {
                        HapticFeedback.selectionClick();
                        setState(() => _activeView = view);
                      },
                      onRegionTap: (region) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedRegion =
                              _selectedRegion?.regionId == region.regionId
                              ? null
                              : region;
                        });
                      },
                      onExploreMuscle: widget.onExploreMuscle,
                    ),
                    const SizedBox(height: 16),
                    QuickStartStrip(
                      pausedSession: pausedSession.firstOrNull,
                      routines: routines,
                      onResumePaused: pausedSession.isEmpty
                          ? null
                          : () => widget.onResumePausedSession?.call(
                              pausedSession.first,
                            ),
                      onStartFreeWorkout: widget.onStartFreeWorkout,
                      onStartRoutine: widget.onStartRoutine,
                    ),
                    const SizedBox(height: 16),
                    RecentSummaryCards(
                      recentSessions: completedSessions,
                      weightMetrics: weightMetrics,
                      weightUnit: settings.weightUnit,
                      onTapBodyWeight: widget.onOpenBodyWeightAnalytics,
                    ),
                  ]),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                key: const Key('home-bottom-spacer'),
                height: math.max(
                  isRestActive ? 192.0 : 112.0,
                  MediaQuery.paddingOf(context).bottom + 24.0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  DateTimeRange _resolveRange(DateTime now) {
    final todayStart = DateTime(now.year, now.month, now.day);
    final custom = _customRange;
    if (_window == _HeatmapWindow.custom && custom != null) {
      return custom;
    }
    final days = switch (_window) {
      _HeatmapWindow.days7 => 7,
      _HeatmapWindow.days14 => 14,
      _HeatmapWindow.days30 => 30,
      _HeatmapWindow.custom => 7,
    };
    return DateTimeRange(
      start: todayStart.subtract(Duration(days: days)),
      end: now,
    );
  }

  Future<void> _handleWindowTap(
    BuildContext context,
    _HeatmapWindow window,
  ) async {
    HapticFeedback.selectionClick();
    if (window != _HeatmapWindow.custom) {
      setState(() => _window = window);
      return;
    }
    final now = DateTime.now();
    final initial =
        _customRange ??
        DateTimeRange(
          start: DateTime(now.year, now.month, now.day).subtract(
            const Duration(days: 7),
          ),
          end: DateTime(now.year, now.month, now.day),
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        _window = _HeatmapWindow.custom;
        _customRange = picked;
      });
    }
  }

  int _countStimulatedSets({
    required Iterable<WorkoutSession> sessions,
    required Map<String, ExerciseTemplate> templatesById,
    required String muscleGroupId,
    required DateTime rangeStart,
    required DateTime rangeEnd,
  }) {
    final normalizedEnd = DateTime(
      rangeEnd.year,
      rangeEnd.month,
      rangeEnd.day,
      23,
      59,
      59,
      999,
    );
    var count = 0;
    for (final session in sessions) {
      if (session.startedAt.isBefore(rangeStart)) continue;
      if (session.startedAt.isAfter(normalizedEnd)) continue;
      for (final set in session.sets) {
        if (!set.completed) continue;
        final targets =
            templatesById[set.exerciseId]?.targetMuscleIds ?? const <String>[];
        if (targets.contains(muscleGroupId)) {
          count += 1;
        }
      }
    }
    return count;
  }

  void _openSettingsPlaceholder(BuildContext context, AppColors colors) {
    showIronGlassSheet<void>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('设置', style: AppTypography.sectionTitle),
            const SizedBox(height: 8),
            Text(
              '主题外观、重量单位、组间歇提示音及数据备份功能将在完整设置页接入。',
              style: AppTypography.body.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: const Text('知道了'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.weekWorkoutCount,
    required this.colors,
    required this.onOpenAboutAuthor,
    required this.onOpenSettings,
  });

  final int weekWorkoutCount;
  final AppColors colors;
  final VoidCallback onOpenAboutAuthor;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final greetingText = weekWorkoutCount > 0
        ? '本周已练 $weekWorkoutCount 次'
        : '本周准备开练';

    return Row(
      children: [
        Expanded(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Semantics(
                button: true,
                label: '关于作者',
                child: InkWell(
                  key: const Key('home-about-author-button'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: onOpenAboutAuthor,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 2,
                    ),
                    child: Text('IronLog', style: AppTypography.pageTitle),
                  ),
                ),
              ),
              IronGlassSurface(
                tier: IronGlassTier.floating,
                borderRadius: BorderRadius.circular(20),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 15,
                      color: colors.accent,
                    ),
                    const SizedBox(width: 5),
                    RollingText(
                      greetingText,
                      style: AppTypography.tabularNumbers(
                        AppTypography.caption.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IronGlassSurface(
          tier: IronGlassTier.floating,
          borderRadius: BorderRadius.circular(22),
          child: IconButton(
            key: const Key('home-settings-button'),
            tooltip: '设置',
            onPressed: onOpenSettings,
            icon: Icon(Icons.settings_outlined, color: colors.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _HeatmapHeroCard extends StatelessWidget {
  const _HeatmapHeroCard({
    required this.colors,
    required this.window,
    required this.customRange,
    required this.activeView,
    required this.scores,
    required this.bodyArtSex,
    required this.heatmapTone,
    required this.selectedRegion,
    required this.selectedScore,
    required this.selectedSetsCount,
    required this.onSelectWindow,
    required this.onChangeView,
    required this.onRegionTap,
    required this.onExploreMuscle,
  });

  final AppColors colors;
  final _HeatmapWindow window;
  final DateTimeRange? customRange;
  final MuscleView activeView;
  final Map<String, double> scores;
  final String bodyArtSex;
  final String heatmapTone;
  final MuscleRegion? selectedRegion;
  final double selectedScore;
  final int selectedSetsCount;
  final ValueChanged<_HeatmapWindow> onSelectWindow;
  final ValueChanged<MuscleView> onChangeView;
  final ValueChanged<MuscleRegion> onRegionTap;
  final ValueChanged<String> onExploreMuscle;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('肌肉负荷热力图', style: AppTypography.sectionTitle),
              ),
              SegmentedButton<MuscleView>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment<MuscleView>(
                    value: MuscleView.front,
                    label: Text('正面'),
                  ),
                  ButtonSegment<MuscleView>(
                    value: MuscleView.back,
                    label: Text('背面'),
                  ),
                ],
                selected: <MuscleView>{activeView},
                onSelectionChanged: (selection) => onChangeView(selection.first),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _WindowPill(
                  label: '7 天',
                  selected: window == _HeatmapWindow.days7,
                  colors: colors,
                  onTap: () => onSelectWindow(_HeatmapWindow.days7),
                ),
                const SizedBox(width: 8),
                _WindowPill(
                  label: '14 天',
                  selected: window == _HeatmapWindow.days14,
                  colors: colors,
                  onTap: () => onSelectWindow(_HeatmapWindow.days14),
                ),
                const SizedBox(width: 8),
                _WindowPill(
                  label: '30 天',
                  selected: window == _HeatmapWindow.days30,
                  colors: colors,
                  onTap: () => onSelectWindow(_HeatmapWindow.days30),
                ),
                const SizedBox(width: 8),
                _WindowPill(
                  label: customRange != null && window == _HeatmapWindow.custom
                      ? '${customRange!.start.month}/${customRange!.start.day}-${customRange!.end.month}/${customRange!.end.day}'
                      : '自定义',
                  selected: window == _HeatmapWindow.custom,
                  colors: colors,
                  onTap: () => onSelectWindow(_HeatmapWindow.custom),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          MuscleHeatmap(
            scores: scores,
            activeView: activeView,
            selectedRegionId: selectedRegion?.regionId,
            bodyArtSex: bodyArtSex,
            tone: heatmapTone,
            showViewLabels: false,
            showLegend: true,
            onRegionTap: onRegionTap,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: selectedRegion == null
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      '点击热力图中的任意肌群，可查看负荷并直达对应动作库。',
                      style: AppTypography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _SelectedMuscleDetailStrip(
                      region: selectedRegion!,
                      score: selectedScore,
                      setsCount: selectedSetsCount,
                      colors: colors,
                      onExplore: () => onExploreMuscle(selectedRegion!.groupId),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _WindowPill extends StatelessWidget {
  const _WindowPill({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? colors.accent.withValues(alpha: 0.16)
              : colors.canvas.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? colors.accent : colors.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: selected ? colors.accent : colors.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _SelectedMuscleDetailStrip extends StatelessWidget {
  const _SelectedMuscleDetailStrip({
    required this.region,
    required this.score,
    required this.setsCount,
    required this.colors,
    required this.onExplore,
  });

  final MuscleRegion region;
  final double score;
  final int setsCount;
  final AppColors colors;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final percent = (score.clamp(0.0, 1.0) * 100).round();
    final muscleName = localizedMuscleName(region.groupId);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.glassTint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(muscleName, style: AppTypography.cardTitle),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$percent%',
                        style: AppTypography.tabularNumbers(
                          AppTypography.label.copyWith(color: colors.accent),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '窗口内有效刺激 $setsCount 组',
                  style: AppTypography.tabularNumbers(
                    AppTypography.caption.copyWith(color: colors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: onExplore,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('去练该部位动作'),
          ),
        ],
      ),
    );
  }
}
