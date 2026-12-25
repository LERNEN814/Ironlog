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
import '../../core/providers/derived_analytics_providers.dart';
import '../../core/providers/repository_providers.dart';
import '../../core/providers/settings_providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/ui/glass/glass_card.dart';
import '../../core/ui/glass/glass_sheet.dart';
import '../../core/ui/glass/iron_glass_surface.dart';
import '../../core/ui/motion/chromatic_bloom_text.dart';
import '../../core/ui/motion/entrance.dart';
import '../../core/ui/motion/glide_option_selector.dart';
import '../../core/ui/motion/iron_haptics.dart';
import '../../core/ui/motion/rolling_text.dart';
import '../../core/ui/motion/spring_page_route.dart';
import '../exercises/presentation/exercise_localization.dart';
import '../heatmap/application/muscle_load_aggregator.dart';
import '../heatmap/application/muscle_recovery_calculator.dart';
import '../heatmap/domain/ironlog_muscle_mapping.dart';
import '../heatmap/domain/muscle_region.dart';
import '../heatmap/presentation/gymmane/body_art.dart';
import '../heatmap/presentation/gymmane/body_map.dart';
import '../heatmap/presentation/gymmane/kit_colors_bridge.dart';
import '../heatmap/presentation/widgets/muscle_heatmap.dart';
import '../settings/about_author_page.dart';
import '../workout/application/rest_timer_controller.dart';
import 'widgets/quick_start_strip.dart';
import 'widgets/recent_summary_cards.dart';

enum _HeatmapWindow { days7, days14, days30, custom }

enum _HeatmapMode { load, recovery }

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
  _HeatmapMode _heatmapMode = _HeatmapMode.load;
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
    final metrics =
        ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];

    final templatesById = ref.watch(exerciseLookupProvider);
    final allTemplates = templatesById.values;
    final referenceOneRm = ref.watch(referenceOneRmByExerciseProvider);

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
      referenceOneRmByExercise: referenceOneRm,
      minBaselineFloor: _resolveLoadFloor(range),
    );
    final recoverySnapshot = ref.watch(muscleRecoverySnapshotProvider);

    final unfinishedSessions = sessions
        .where((session) => session.isUnfinished)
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
                      mode: _heatmapMode,
                      window: _window,
                      customRange: _customRange,
                      scores: scores,
                      recoverySnapshot: recoverySnapshot,
                      recoverySpeed: settings.recoverySpeed,
                      bodyArtSex: settings.bodyArtSex,
                      heatmapTone: settings.heatmapTone,
                      selectedRegion: selectedRegion,
                      selectedScore: selectedScore,
                      selectedSetsCount: selectedSetsCount,
                      onChangeMode: (mode) {
                        setState(() => _heatmapMode = mode);
                      },
                      onSelectWindow: (window) =>
                          _handleWindowTap(context, window),
                      onSelectRecoverySpeed: (speed) async {
                        await ref
                            .read(appSettingsProvider.notifier)
                            .setRecoverySpeed(settings, speed);
                      },
                      onRegionTap: (region) {
                        IronHaptics.selection();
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
                      pausedSession: unfinishedSessions.firstOrNull,
                      routines: routines,
                      onResumePaused: unfinishedSessions.isEmpty
                          ? null
                          : () => widget.onResumePausedSession?.call(
                              unfinishedSessions.first,
                            ),
                      onStartFreeWorkout: widget.onStartFreeWorkout,
                      onStartRoutine: widget.onStartRoutine,
                    ),
                    const SizedBox(height: 16),
                    RecentSummaryCards(
                      recentSessions: completedSessions,
                      unfinishedSessions: unfinishedSessions,
                      weightMetrics: weightMetrics,
                      weightUnit: settings.weightUnit,
                      onResumeSession: widget.onResumePausedSession,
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

  double _resolveLoadFloor(DateTimeRange range) {
    final days = (range.end.difference(range.start).inDays + 1).clamp(1, 90);
    return switch (_window) {
      _HeatmapWindow.days7 => 6.0,
      _HeatmapWindow.days14 => 10.0,
      _HeatmapWindow.days30 => 16.0,
      _HeatmapWindow.custom => (days * 0.7).clamp(4.0, 18.0),
    };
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
      start: todayStart.subtract(Duration(days: days - 1)),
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
                      child: ChromaticBloomText(
                        'IronLog',
                        style: AppTypography.pageTitle,
                      ),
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
    required this.mode,
    required this.window,
    required this.customRange,
    required this.scores,
    required this.recoverySnapshot,
    required this.recoverySpeed,
    required this.bodyArtSex,
    required this.heatmapTone,
    required this.selectedRegion,
    required this.selectedScore,
    required this.selectedSetsCount,
    required this.onChangeMode,
    required this.onSelectWindow,
    required this.onSelectRecoverySpeed,
    required this.onRegionTap,
    required this.onExploreMuscle,
  });

  final AppColors colors;
  final _HeatmapMode mode;
  final _HeatmapWindow window;
  final DateTimeRange? customRange;
  final Map<String, double> scores;
  final MuscleRecoverySnapshot recoverySnapshot;
  final int recoverySpeed;
  final String bodyArtSex;
  final String heatmapTone;
  final MuscleRegion? selectedRegion;
  final double selectedScore;
  final int selectedSetsCount;
  final ValueChanged<_HeatmapMode> onChangeMode;
  final ValueChanged<_HeatmapWindow> onSelectWindow;
  final ValueChanged<int> onSelectRecoverySpeed;
  final ValueChanged<MuscleRegion> onRegionTap;
  final ValueChanged<String> onExploreMuscle;

  @override
  Widget build(BuildContext context) {
    final gc = HeatmapKitColors.of(context);
    final art = bodyArtFor(bodyArtSex);
    final selectedGymId = selectedRegion == null
        ? null
        : toGymManeMuscleId(selectedRegion!.groupId);

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  mode == _HeatmapMode.load ? '肌肉负荷热力图' : '肌肉恢复进度',
                  style: AppTypography.sectionTitle,
                ),
              ),
              SizedBox(
                width: 132,
                child: GlideOptionSelector<_HeatmapMode>(
                  key: const Key('heatmap-mode-toggle'),
                  height: 36,
                  outerRadius: 20,
                  inset: 3,
                  compact: true,
                  options: const [
                    GlideOption<_HeatmapMode>(
                      value: _HeatmapMode.load,
                      label: '负荷',
                    ),
                    GlideOption<_HeatmapMode>(
                      value: _HeatmapMode.recovery,
                      label: '恢复',
                    ),
                  ],
                  selected: mode,
                  onChanged: onChangeMode,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (mode == _HeatmapMode.load) ...[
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
                        onExplore: () =>
                            onExploreMuscle(selectedRegion!.groupId),
                      ),
                    ),
            ),
          ] else ...[
            _RecoveryOverviewHeader(
              snapshot: recoverySnapshot,
              recoverySpeed: recoverySpeed,
              gc: gc,
              colors: colors,
              onSelectSpeed: onSelectRecoverySpeed,
            ),
            const SizedBox(height: 14),
            BodyRecoveryMap(
              key: const Key('home-body-recovery-map'),
              recovery: recoverySnapshot.recoveryByGymId,
              focus: selectedGymId,
              art: art,
              onTap: (gymId) {
                final region = muscleRegionForGymManeId(gymId, art: art);
                if (region != null) onRegionTap(region);
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  '疲劳',
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                for (var i = 0; i <= 4; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Container(
                      height: 7,
                      decoration: BoxDecoration(
                        color: recoveryColor(gc, i / 4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Text(
                  '已恢复',
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: selectedRegion == null || selectedGymId == null
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        '点击任意肌群，可查看当前恢复百分比与预计可再训练时间。',
                        style: AppTypography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _RecoveryMuscleDetailStrip(
                        region: selectedRegion!,
                        gymId: selectedGymId,
                        snapshot: recoverySnapshot,
                        gc: gc,
                        colors: colors,
                        onExplore: () =>
                            onExploreMuscle(selectedRegion!.groupId),
                      ),
                    ),
            ),
          ],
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

class _RecoveryOverviewHeader extends StatelessWidget {
  const _RecoveryOverviewHeader({
    required this.snapshot,
    required this.recoverySpeed,
    required this.gc,
    required this.colors,
    required this.onSelectSpeed,
  });

  final MuscleRecoverySnapshot snapshot;
  final int recoverySpeed;
  final HeatmapKitColors gc;
  final AppColors colors;
  final ValueChanged<int> onSelectSpeed;

  @override
  Widget build(BuildContext context) {
    final overall = snapshot.overallPercent;
    final tired = snapshot.stillRecoveringIds;
    final subtitle = tired.isEmpty
        ? '全部肌群已恢复就绪'
        : '恢复中：${tired.take(3).map((id) => gymManeMuscleLabelsZh[id] ?? id).join(' · ')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(
              width: 46,
              height: 46,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: overall / 100,
                      strokeWidth: 4.5,
                      strokeCap: StrokeCap.round,
                      backgroundColor: gc.bgRaised2,
                      color: recoveryColor(gc, overall / 100),
                    ),
                  ),
                  Text(
                    '$overall',
                    style: AppTypography.tabularNumbers(
                      AppTypography.label.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '整体恢复 $overall%',
                    style: AppTypography.cardTitle.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '恢复速度',
              style: AppTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GlideOptionSelector<int>(
                key: const Key('recovery-speed-selector'),
                height: 34,
                outerRadius: 18,
                inset: 3,
                compact: true,
                options: [
                  for (var speed = 0; speed <= 2; speed++)
                    GlideOption<int>(
                      value: speed,
                      label: localizedRecoverySpeedLabel(speed),
                    ),
                ],
                selected: recoverySpeed.clamp(0, 2),
                onChanged: onSelectSpeed,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RecoveryMuscleDetailStrip extends StatelessWidget {
  const _RecoveryMuscleDetailStrip({
    required this.region,
    required this.gymId,
    required this.snapshot,
    required this.gc,
    required this.colors,
    required this.onExplore,
  });

  final MuscleRegion region;
  final String gymId;
  final MuscleRecoverySnapshot snapshot;
  final HeatmapKitColors gc;
  final AppColors colors;
  final VoidCallback onExplore;

  String _formatHours(int hours) =>
      hours < 48 ? '$hours 小时' : '${(hours / 24).round()} 天';

  @override
  Widget build(BuildContext context) {
    final value = snapshot.recoveryOf(gymId);
    final percent = (value * 100).round();
    final toMid = value < 0.5 ? snapshot.hoursUntilHalf(gymId) : null;
    final toReady = value < 0.8 ? snapshot.hoursUntilReady(gymId) : null;
    final (stateLabel, stateColor) = value < 0.5
        ? ('疲劳', gc.danger)
        : value < 0.8
        ? ('恢复中', gc.warn)
        : ('已恢复', gc.sage);
    final timingParts = <String>[
      if (toMid != null) '约 ${_formatHours(toMid)} 恢复至 50%',
      if (toReady != null) '约 ${_formatHours(toReady)} 可再次训练',
      if (toReady == null) '当前已恢复，可安排训练',
    ];

    return Container(
      key: ValueKey('recovery-detail-$gymId'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.canvas.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                gymManeMuscleLabelsZh[gymId] ?? localizedMuscleName(region.groupId),
                style: AppTypography.cardTitle,
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: stateColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  stateLabel,
                  style: AppTypography.caption.copyWith(
                    color: stateColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '$percent%',
                style: AppTypography.tabularNumbers(
                  AppTypography.sectionTitle.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              Widget zone(double from, double to, Color c) => Positioned(
                left: w * from + (from > 0 ? 2 : 0),
                width: math.max(0, w * (to - from) - (from > 0 ? 2 : 0)),
                top: 3,
                height: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
              return SizedBox(
                height: 14,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    zone(0, 0.5, gc.danger),
                    zone(0.5, 0.8, gc.warn),
                    zone(0.8, 1.0, gc.sage),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: value.clamp(0.0, 1.0)),
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => Positioned(
                        left: (w * v - 7).clamp(0.0, math.max(0.0, w - 14)),
                        top: 0,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: recoveryColor(gc, v),
                            shape: BoxShape.circle,
                            border: Border.all(color: gc.bgRaised, width: 2.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  timingParts.join(' · '),
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: onExplore,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('去练该部位动作'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
