import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/glass/glass_sheet.dart';
import '../../../core/ui/motion/entrance.dart';
import '../../../core/ui/motion/rolling_text.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../workout/application/exercise_ranking.dart';
import '../../workout/application/weight_utils.dart';
import '../domain/one_rm_calculator.dart';

/// Multi-formula, volume-aware 1RM analytics center displaying peak/latest
/// composite 1RM, confidence band, multi-set steady-state bonus, 5-formula
/// breakdown, and e1RM history trend chart.
class OneRmSection extends ConsumerStatefulWidget {
  const OneRmSection({super.key});

  @override
  ConsumerState<OneRmSection> createState() => _OneRmSectionState();
}

class _OneRmSectionState extends ConsumerState<OneRmSection> {
  String? _selectedExerciseId;
  bool _showLatestBreakdown = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final savedTemplates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final dataset =
        ref.watch(exerciseDatasetProvider).valueOrNull ??
        const <ExerciseTemplate>[];

    final catalogById = <String, ExerciseTemplate>{
      for (final ex in dataset) ex.id: ex,
      for (final ex in savedTemplates) ex.id: ex,
    };

    // Ensure exercises present in completed sessions remain selectable even if
    // their template was deleted or came from an imported legacy backup.
    final now = DateTime.now().toUtc();
    for (final session in sessions) {
      if (!session.isCompleted) continue;
      for (final set in session.sets) {
        final id = set.exerciseId.trim();
        if (id.isNotEmpty && !catalogById.containsKey(id)) {
          catalogById[id] = ExerciseTemplate(
            id: id,
            name: id,
            createdAt: now,
            updatedAt: now,
          );
        }
      }
    }

    final usageStats = computeExerciseUsageStats(sessions);
    final rankedCatalog = rankExercisesForSelection(
      exercises: catalogById.values,
      pinnedIds: settings.pinnedExerciseIds.toSet(),
      stats: usageStats,
    );

    final summariesById = <String, ExerciseOneRmSummary>{};
    for (final ex in rankedCatalog) {
      if ((usageStats[ex.id]?.usageCount ?? 0) == 0 &&
          !sessions.any(
            (s) => s.isCompleted && s.sets.any((set) => set.exerciseId == ex.id),
          )) {
        continue;
      }
      final summary = OneRmCalculator.summarizeExercise(sessions, ex.id);
      if (summary != null) {
        summariesById[ex.id] = summary;
      }
    }

    final exercisesWithData = rankedCatalog
        .where((ex) => summariesById.containsKey(ex.id))
        .toList(growable: false);

    final selectedId = _resolveSelectedId(
      rankedCatalog: rankedCatalog,
      exercisesWithData: exercisesWithData,
    );
    final selectedExercise = selectedId == null ? null : catalogById[selectedId];
    final summary = selectedId == null ? null : summariesById[selectedId];

    return RiseScope(
      id: 'ironlog-one-rm',
      child: CustomScrollView(
        key: const PageStorageKey('one-rm-scroll'),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 128),
            sliver: SliverList(
              delegate: SliverChildListDelegate(
                riseAll([
              _ExerciseSelectorCard(
                selectedExercise: selectedExercise,
                exercisesWithData: exercisesWithData,
                rankedCatalog: rankedCatalog,
                summariesById: summariesById,
                pinnedIds: settings.pinnedExerciseIds.toSet(),
                weightUnit: settings.weightUnit,
                colors: colors,
                onSelectExercise: (id) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedExerciseId = id;
                    _showLatestBreakdown = false;
                  });
                },
                onOpenPicker: () => _openExercisePicker(
                  context: context,
                  rankedCatalog: rankedCatalog,
                  summariesById: summariesById,
                  pinnedIds: settings.pinnedExerciseIds.toSet(),
                  weightUnit: settings.weightUnit,
                ),
              ),
              const SizedBox(height: 12),
              if (summary == null)
                _EmptyOneRmCard(
                  selectedExercise: selectedExercise,
                  colors: colors,
                )
              else ...[
                _OneRmHeroCard(
                  summary: summary,
                  showLatest: _showLatestBreakdown,
                  weightUnit: settings.weightUnit,
                  colors: colors,
                  onToggleSession: (showLatest) {
                    HapticFeedback.selectionClick();
                    setState(() => _showLatestBreakdown = showLatest);
                  },
                ),
                const SizedBox(height: 12),
                _FormulaBreakdownCard(
                  estimate: _showLatestBreakdown ? summary.latest : summary.peak,
                  weightUnit: settings.weightUnit,
                  colors: colors,
                ),
                const SizedBox(height: 12),
                _OneRmTrendChartCard(
                  history: summary.history,
                  weightUnit: settings.weightUnit,
                  colors: colors,
                ),
              ],
            ])),
          ),
        ),
      ],
      ),
    );
  }

  String? _resolveSelectedId({
    required List<ExerciseTemplate> rankedCatalog,
    required List<ExerciseTemplate> exercisesWithData,
  }) {
    if (_selectedExerciseId != null &&
        rankedCatalog.any((ex) => ex.id == _selectedExerciseId)) {
      return _selectedExerciseId;
    }
    if (exercisesWithData.isNotEmpty) {
      return exercisesWithData.first.id;
    }
    if (rankedCatalog.isNotEmpty) {
      return rankedCatalog.first.id;
    }
    return null;
  }

  Future<void> _openExercisePicker({
    required BuildContext context,
    required List<ExerciseTemplate> rankedCatalog,
    required Map<String, ExerciseOneRmSummary> summariesById,
    required Set<String> pinnedIds,
    required WeightUnit weightUnit,
  }) async {
    final pickedId = await showIronGlassSheet<String>(
      context: context,
      builder: (_) => _OneRmExercisePickerSheet(
        rankedCatalog: rankedCatalog,
        summariesById: summariesById,
        pinnedIds: pinnedIds,
        selectedId: _selectedExerciseId,
        weightUnit: weightUnit,
      ),
    );
    if (pickedId != null && mounted) {
      setState(() {
        _selectedExerciseId = pickedId;
        _showLatestBreakdown = false;
      });
    }
  }
}

class _ExerciseSelectorCard extends StatelessWidget {
  const _ExerciseSelectorCard({
    required this.selectedExercise,
    required this.exercisesWithData,
    required this.rankedCatalog,
    required this.summariesById,
    required this.pinnedIds,
    required this.weightUnit,
    required this.colors,
    required this.onSelectExercise,
    required this.onOpenPicker,
  });

  final ExerciseTemplate? selectedExercise;
  final List<ExerciseTemplate> exercisesWithData;
  final List<ExerciseTemplate> rankedCatalog;
  final Map<String, ExerciseOneRmSummary> summariesById;
  final Set<String> pinnedIds;
  final WeightUnit weightUnit;
  final AppColors colors;
  final ValueChanged<String> onSelectExercise;
  final VoidCallback onOpenPicker;

  @override
  Widget build(BuildContext context) {
    final selected = selectedExercise;
    final quickList = exercisesWithData.take(10).toList(growable: false);

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '分析动作',
                      style: AppTypography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selected == null
                          ? '暂无可选动作'
                          : localizedExerciseName(selected.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.sectionTitle,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (rankedCatalog.isNotEmpty)
                FilledButton.tonalIcon(
                  onPressed: onOpenPicker,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('切换动作'),
                ),
            ],
          ),
          if (quickList.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: quickList.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final ex = quickList[index];
                  final isSelected = ex.id == selected?.id;
                  final isPinned = pinnedIds.contains(ex.id);
                  return ChoiceChip(
                    avatar: isPinned
                        ? Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: isSelected
                                ? colors.accent
                                : colors.textSecondary,
                          )
                        : null,
                    label: Text(
                      localizedExerciseName(ex.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    selected: isSelected,
                    selectedColor: colors.accent.withValues(alpha: 0.18),
                    onSelected: (_) => onSelectExercise(ex.id),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OneRmHeroCard extends StatelessWidget {
  const _OneRmHeroCard({
    required this.summary,
    required this.showLatest,
    required this.weightUnit,
    required this.colors,
    required this.onToggleSession,
  });

  final ExerciseOneRmSummary summary;
  final bool showLatest;
  final WeightUnit weightUnit;
  final AppColors colors;
  final ValueChanged<bool> onToggleSession;

  @override
  Widget build(BuildContext context) {
    final peakKg = summary.peak.compositeKg;
    final latestKg = summary.latest.compositeKg;
    final peakDisplay = kgToDisplayWeight(peakKg, weightUnit);
    final latestDisplay = kgToDisplayWeight(latestKg, weightUnit);
    final deltaDisplay = latestDisplay - peakDisplay;
    final sameSession = summary.peak.sessionId == summary.latest.sessionId;
    final activeEstimate = showLatest ? summary.latest : summary.peak;

    final deltaLabel = (sameSession || deltaDisplay.abs() < 0.05)
        ? '最近 ${latestDisplay.toStringAsFixed(1)} ${weightUnit.name} · 当前即巅峰'
        : '最近 ${latestDisplay.toStringAsFixed(1)} ${weightUnit.name} · 距巅峰 ${deltaDisplay.toStringAsFixed(1)} ${weightUnit.name}';

    final lowDisplay = kgToDisplayWeight(
      activeEstimate.confidenceLowKg,
      weightUnit,
    ).toStringAsFixed(1);
    final highDisplay = kgToDisplayWeight(
      activeEstimate.confidenceHighKg,
      weightUnit,
    ).toStringAsFixed(1);

    final bonusDisplay = kgToDisplayWeight(
      activeEstimate.multiSetBonusKg,
      weightUnit,
    );
    final topWeightDisplay = kgToDisplayWeight(
      activeEstimate.topSetWeightKg,
      weightUnit,
    );
    final topWeightStr =
        (topWeightDisplay - topWeightDisplay.roundToDouble()).abs() < 0.05
        ? '${topWeightDisplay.round()}'
        : topWeightDisplay.toStringAsFixed(1);

    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '历史巅峰综合 1RM',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              if (!sameSession) ...[
                const SizedBox(width: 8),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  segments: const [
                    ButtonSegment<bool>(value: false, label: Text('巅峰')),
                    ButtonSegment<bool>(value: true, label: Text('最近')),
                  ],
                  selected: <bool>{showLatest},
                  onSelectionChanged: (sel) => onToggleSession(sel.first),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          RollingText(
            formatWeightLabel(peakKg, weightUnit),
            style: AppTypography.tabularNumbers(
              AppTypography.heroMetric.copyWith(color: colors.accent),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            deltaLabel,
            style: AppTypography.tabularNumbers(
              AppTypography.caption.copyWith(
                color: colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icon: Icons.straighten_rounded,
                label: '置信区间 $lowDisplay – $highDisplay ${weightUnit.name}',
                color: colors.textSecondary,
              ),
              if (activeEstimate.multiSetBonusKg > 0.05)
                _InfoChip(
                  icon: Icons.auto_awesome_rounded,
                  label:
                      '+${bonusDisplay.toStringAsFixed(1)} ${weightUnit.name} · 基于 ${activeEstimate.qualifyingSetCount}×${activeEstimate.topSetReps}@$topWeightStr${weightUnit.name} 多组稳态修正',
                  color: colors.recoveryLow,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: AppTypography.tabularNumbers(
                AppTypography.label.copyWith(color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormulaBreakdownCard extends StatelessWidget {
  const _FormulaBreakdownCard({
    required this.estimate,
    required this.weightUnit,
    required this.colors,
  });

  final SessionOneRmEstimate estimate;
  final WeightUnit weightUnit;
  final AppColors colors;

  String _formulaName(OneRmFormula formula) {
    return switch (formula) {
      OneRmFormula.epley => 'Epley',
      OneRmFormula.brzycki => 'Brzycki',
      OneRmFormula.wathan => 'Wathan',
      OneRmFormula.lombardi => 'Lombardi',
      OneRmFormula.oconner => "O'Conner",
    };
  }

  String _weightPercent(double weight) {
    final pct = weight * 100;
    return (pct - pct.roundToDouble()).abs() < 0.05
        ? '${pct.round()}%'
        : '${pct.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final maxAdjusted = estimate.breakdown
        .map((e) => e.adjustedKg)
        .fold<double>(1.0, math.max);

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('五算法透明对照', style: AppTypography.cardTitle)),
              Text(
                DateFormat('MM月dd日').format(estimate.date.toLocal()),
                style: AppTypography.caption.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < estimate.breakdown.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _FormulaRow(
              name: _formulaName(estimate.breakdown[i].formula),
              weightLabel: '权重 ${_weightPercent(estimate.breakdown[i].weight)}',
              singleSetLabel:
                  '单组 ${formatWeightLabel(estimate.breakdown[i].singleSetKg, weightUnit)}',
              adjustedLabel: formatWeightLabel(
                estimate.breakdown[i].adjustedKg,
                weightUnit,
              ),
              progress: (estimate.breakdown[i].adjustedKg / maxAdjusted).clamp(
                0.0,
                1.0,
              ),
              colors: colors,
            ),
          ],
        ],
      ),
    );
  }
}

class _FormulaRow extends StatelessWidget {
  const _FormulaRow({
    required this.name,
    required this.weightLabel,
    required this.singleSetLabel,
    required this.adjustedLabel,
    required this.progress,
    required this.colors,
  });

  final String name;
  final String weightLabel;
  final String singleSetLabel;
  final String adjustedLabel;
  final double progress;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyStrong,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                weightLabel,
                style: AppTypography.tabularNumbers(
                  AppTypography.label.copyWith(color: colors.accent),
                ),
              ),
            ),
            const Spacer(),
            Text(
              adjustedLabel,
              style: AppTypography.tabularNumbers(
                AppTypography.bodyStrong.copyWith(color: colors.textPrimary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Text(
              singleSetLabel,
              style: AppTypography.tabularNumbers(
                AppTypography.caption.copyWith(color: colors.textSecondary),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: colors.textSecondary.withValues(alpha: 0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OneRmTrendChartCard extends StatelessWidget {
  const _OneRmTrendChartCard({
    required this.history,
    required this.weightUnit,
    required this.colors,
  });

  final List<SessionOneRmEstimate> history;
  final WeightUnit weightUnit;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final values = history
        .map((e) => kgToDisplayWeight(e.compositeKg, weightUnit))
        .toList(growable: false);
    final spots = <FlSpot>[
      for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i]),
    ];

    var minY = values.reduce(math.min);
    var maxY = values.reduce(math.max);
    if ((maxY - minY).abs() < 1.0) {
      minY = math.max(0, minY - 5);
      maxY += 5;
    } else {
      final pad = (maxY - minY) * 0.2;
      minY = math.max(0, minY - pad);
      maxY += pad;
    }

    final minX = history.length == 1 ? -0.5 : 0.0;
    final maxX = history.length == 1 ? 0.5 : (history.length - 1).toDouble();

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('e1RM 历史趋势', style: AppTypography.cardTitle)),
              Text(
                '${history.length} 次训练',
                style: AppTypography.tabularNumbers(
                  AppTypography.caption.copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                minX: minX,
                maxX: maxX,
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: colors.textSecondary.withValues(alpha: 0.12),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 42,
                      getTitlesWidget: (value, meta) => Text(
                        value.toStringAsFixed(0),
                        style: AppTypography.tabularNumbers(
                          AppTypography.label.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: math.max(1, (history.length / 4).ceilToDouble()),
                      getTitlesWidget: (value, meta) {
                        final idx = value.round();
                        if ((value - idx).abs() > 0.01 ||
                            idx < 0 ||
                            idx >= history.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat(
                              'M/d',
                            ).format(history[idx].date.toLocal()),
                            style: AppTypography.tabularNumbers(
                              AppTypography.label.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final idx = spot.x.round().clamp(0, history.length - 1);
                        final dateStr = DateFormat(
                          'MM/dd',
                        ).format(history[idx].date.toLocal());
                        return LineTooltipItem(
                          '$dateStr\n${spot.y.toStringAsFixed(1)} ${weightUnit.name}',
                          AppTypography.tabularNumbers(
                            AppTypography.caption.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: history.length > 2,
                    color: colors.accent,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: colors.accent.withValues(alpha: 0.14),
                    ),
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

class _EmptyOneRmCard extends StatelessWidget {
  const _EmptyOneRmCard({
    required this.selectedExercise,
    required this.colors,
  });

  final ExerciseTemplate? selectedExercise;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.insights_rounded, size: 32, color: colors.accent),
          const SizedBox(height: 10),
          Text(
            selectedExercise == null ? '暂无 1RM 分析数据' : '该动作暂无推算 1RM 记录',
            style: AppTypography.cardTitle,
          ),
          const SizedBox(height: 6),
          Text(
            '完成包含有效重量与次数的非热身正式组后，这里会自动展示五算法综合 1RM 与走势曲线。',
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _OneRmExercisePickerSheet extends StatefulWidget {
  const _OneRmExercisePickerSheet({
    required this.rankedCatalog,
    required this.summariesById,
    required this.pinnedIds,
    required this.selectedId,
    required this.weightUnit,
  });

  final List<ExerciseTemplate> rankedCatalog;
  final Map<String, ExerciseOneRmSummary> summariesById;
  final Set<String> pinnedIds;
  final String? selectedId;
  final WeightUnit weightUnit;

  @override
  State<_OneRmExercisePickerSheet> createState() =>
      _OneRmExercisePickerSheetState();
}

class _OneRmExercisePickerSheetState extends State<_OneRmExercisePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final q = _query.trim().toLowerCase();
    final withData = <ExerciseTemplate>[];
    final withoutData = <ExerciseTemplate>[];
    for (final ex in widget.rankedCatalog) {
      if (q.isNotEmpty) {
        final searchable =
            '${localizedExerciseSearchText(ex.name)} ${localizedEquipment(ex.equipment)}';
        if (!searchable.contains(q)) continue;
      }
      if (widget.summariesById.containsKey(ex.id)) {
        withData.add(ex);
      } else {
        withoutData.add(ex);
      }
    }
    final ordered = [...withData, ...withoutData];
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('选择 1RM 分析动作', style: AppTypography.sectionTitle),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: '搜索动作名称或器械',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: Material(
              type: MaterialType.transparency,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: ordered.length,
                itemBuilder: (context, index) {
                  final ex = ordered[index];
                  final summary = widget.summariesById[ex.id];
                  final selected = ex.id == widget.selectedId;
                  return ListTile(
                    leading: Icon(
                      widget.pinnedIds.contains(ex.id)
                          ? Icons.push_pin_rounded
                          : Icons.fitness_center_rounded,
                      color: selected ? colors.accent : colors.textSecondary,
                      size: 20,
                    ),
                    title: Text(
                      localizedExerciseName(ex.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      summary == null
                          ? '暂无记录'
                          : '巅峰 ${formatWeightLabel(summary.peak.compositeKg, widget.weightUnit)}',
                      style: AppTypography.tabularNumbers(
                        AppTypography.caption.copyWith(
                          color: summary == null
                              ? colors.textSecondary
                              : colors.accent,
                        ),
                      ),
                    ),
                    trailing: selected
                        ? Icon(Icons.check_rounded, color: colors.accent)
                        : null,
                    onTap: () => Navigator.of(context).pop(ex.id),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
