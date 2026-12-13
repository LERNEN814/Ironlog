import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/body_metric.dart';
import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/motion/entrance.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../heatmap/application/muscle_load_aggregator.dart';
import '../../workout/application/weight_utils.dart';
import '../domain/personal_records.dart';

enum _WeightRange { days30, days90, all }

/// Body weight quick-entry, range-filtered weight line chart, weekly completed
/// training volume trend, and absolute weight PR leaderboard.
class BodyWeightTrendsSection extends ConsumerStatefulWidget {
  const BodyWeightTrendsSection({super.key});

  @override
  ConsumerState<BodyWeightTrendsSection> createState() =>
      _BodyWeightTrendsSectionState();
}

class _BodyWeightTrendsSectionState
    extends ConsumerState<BodyWeightTrendsSection> {
  static const Uuid _uuid = Uuid();

  final TextEditingController _weightController = TextEditingController();
  _WeightRange _range = _WeightRange.days30;
  bool _savingWeight = false;

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _saveQuickWeight(WeightUnit unit) async {
    if (_savingWeight) return;
    final parsed = double.tryParse(_weightController.text.trim());
    if (parsed == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请输入有效的体重数字。')));
      return;
    }
    final kgValue = displayWeightToKg(parsed, unit);
    if (!kgValue.isFinite || kgValue <= 0 || kgValue > 500) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请输入合理范围内的体重数值。')));
      return;
    }

    setState(() => _savingWeight = true);
    HapticFeedback.mediumImpact();
    try {
      await ref
          .read(bodyMetricsProvider.notifier)
          .save(
            BodyMetric(
              id: _uuid.v4(),
              measuredAt: DateTime.now().toUtc(),
              type: BodyMetricType.weight,
              value: kgValue,
              unit: 'kg',
            ),
          );
      if (!mounted) return;
      _weightController.clear();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已记录体重。')));
    } finally {
      if (mounted) {
        setState(() => _savingWeight = false);
      }
    }
  }

  List<BodyMetric> _filterWeightMetrics(List<BodyMetric> all) {
    final sorted =
        all.where((metric) => metric.type == BodyMetricType.weight).toList()
          ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    if (_range == _WeightRange.all) return sorted;

    final days = _range == _WeightRange.days30 ? 30 : 90;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return sorted
        .where((metric) => !metric.measuredAt.toLocal().isBefore(cutoff))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final metrics =
        ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
    final sessions =
        ref.watch(workoutSessionsProvider).valueOrNull ??
        const <WorkoutSession>[];
    final savedTemplates =
        ref.watch(exerciseTemplatesProvider).valueOrNull ??
        const <ExerciseTemplate>[];
    final datasetTemplates =
        ref.watch(exerciseDatasetProvider).valueOrNull ??
        const <ExerciseTemplate>[];

    final namesById = <String, String>{
      for (final template in datasetTemplates)
        template.id: localizedExerciseName(template.name),
      for (final template in savedTemplates)
        template.id: localizedExerciseName(template.name),
    };

    final allWeights =
        metrics.where((m) => m.type == BodyMetricType.weight).toList()
          ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final visibleWeights = _filterWeightMetrics(metrics);

    final completedSessions = sessions
        .where((session) => session.isCompleted)
        .toList(growable: false);
    final totalVolumeKg = totalCompletedVolume(completedSessions);

    final records = personalRecordsByExercise(sessions).entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });

    return RiseScope(
      id: 'ironlog-body-weight',
      child: CustomScrollView(
        key: const PageStorageKey('body-weight-scroll'),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 128),
            sliver: SliverList(
              delegate: SliverChildListDelegate(
                riseAll([
              _QuickWeightEntryCard(
                controller: _weightController,
                weightUnit: settings.weightUnit,
                saving: _savingWeight,
                colors: colors,
                onSubmit: () => _saveQuickWeight(settings.weightUnit),
              ),
              const SizedBox(height: 12),
              _BodyWeightChartCard(
                weights: visibleWeights,
                range: _range,
                weightUnit: settings.weightUnit,
                colors: colors,
                onSelectRange: (next) {
                  HapticFeedback.selectionClick();
                  setState(() => _range = next);
                },
              ),
              const SizedBox(height: 12),
              _WeeklyVolumeCard(
                completedSessions: completedSessions,
                totalVolumeKg: totalVolumeKg,
                weightUnit: settings.weightUnit,
                colors: colors,
              ),
              const SizedBox(height: 12),
              _PrLeaderboardCard(
                records: records,
                namesById: namesById,
                weightUnit: settings.weightUnit,
                colors: colors,
              ),
              if (allWeights.isNotEmpty) ...[
                const SizedBox(height: 12),
                _RecentWeightsCard(
                  weights: allWeights.reversed.take(5).toList(growable: false),
                  weightUnit: settings.weightUnit,
                  colors: colors,
                  onTapMetric: (metric) =>
                      _showMetricEditor(context, settings.weightUnit, metric),
                ),
              ],
            ])),
          ),
        ),
      ],
      ),
    );
  }

  Future<void> _showMetricEditor(
    BuildContext context,
    WeightUnit unit,
    BodyMetric existing,
  ) async {
    final result = await showDialog<BodyMetric>(
      context: context,
      builder: (_) => _EditBodyWeightDialog(existing: existing, unit: unit),
    );
    if (result == null || !mounted) return;
    if (result.value < 0) {
      await ref.read(bodyMetricsProvider.notifier).delete(result.id);
    } else {
      await ref.read(bodyMetricsProvider.notifier).save(result);
    }
  }
}

class _QuickWeightEntryCard extends StatelessWidget {
  const _QuickWeightEntryCard({
    required this.controller,
    required this.weightUnit,
    required this.saving,
    required this.colors,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final WeightUnit weightUnit;
  final bool saving;
  final AppColors colors;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('body-weight-quick-input'),
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => onSubmit(),
              style: AppTypography.tabularNumbers(AppTypography.bodyStrong),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.monitor_weight_outlined,
                  color: colors.accent,
                ),
                labelText: '快速记体重 (${weightUnit.name})',
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            key: const Key('body-weight-quick-save'),
            onPressed: saving ? null : onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('记录'),
          ),
        ],
      ),
    );
  }
}

class _BodyWeightChartCard extends StatelessWidget {
  const _BodyWeightChartCard({
    required this.weights,
    required this.range,
    required this.weightUnit,
    required this.colors,
    required this.onSelectRange,
  });

  final List<BodyMetric> weights;
  final _WeightRange range;
  final WeightUnit weightUnit;
  final AppColors colors;
  final ValueChanged<_WeightRange> onSelectRange;

  @override
  Widget build(BuildContext context) {
    final values = weights
        .map((m) => kgToDisplayWeight(m.value, weightUnit))
        .toList(growable: false);
    final latest = values.isNotEmpty ? values.last : null;
    final delta = values.length >= 2 ? values.last - values.first : null;

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('体重趋势', style: AppTypography.cardTitle),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final option in const [
                    (range: _WeightRange.days30, label: '30 天'),
                    (range: _WeightRange.days90, label: '90 天'),
                    (range: _WeightRange.all, label: '全部'),
                  ])
                    ChoiceChip(
                      label: Text(option.label),
                      selected: range == option.range,
                      selectedColor: colors.accent.withValues(alpha: 0.18),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => onSelectRange(option.range),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (values.isEmpty)
            SizedBox(
              height: 140,
              child: Center(
                child: Text(
                  '暂无体重数据',
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 190,
              child: _WeightLineChart(
                weights: weights,
                values: values,
                weightUnit: weightUnit,
                colors: colors,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '最近：${latest!.toStringAsFixed(1)} ${weightUnit.name}',
                    style: AppTypography.tabularNumbers(
                      AppTypography.bodyStrong.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (delta != null)
                    Text(
                      '区间变化 ${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} ${weightUnit.name}',
                      style: AppTypography.tabularNumbers(
                        AppTypography.caption.copyWith(
                          color: delta <= 0 ? colors.recoveryLow : colors.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeightLineChart extends StatelessWidget {
  const _WeightLineChart({
    required this.weights,
    required this.values,
    required this.weightUnit,
    required this.colors,
  });

  final List<BodyMetric> weights;
  final List<double> values;
  final WeightUnit weightUnit;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[
      for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i]),
    ];
    var minY = values.reduce(math.min);
    var maxY = values.reduce(math.max);
    if ((maxY - minY).abs() < 0.8) {
      minY = math.max(0, minY - 3);
      maxY += 3;
    } else {
      final pad = (maxY - minY) * 0.2;
      minY = math.max(0, minY - pad);
      maxY += pad;
    }

    final minX = values.length == 1 ? -0.5 : 0.0;
    final maxX = values.length == 1 ? 0.5 : (values.length - 1).toDouble();

    return LineChart(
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
              reservedSize: 40,
              getTitlesWidget: (value, meta) => Text(
                value.toStringAsFixed(0),
                style: AppTypography.tabularNumbers(
                  AppTypography.label.copyWith(color: colors.textSecondary),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: math.max(1, (weights.length / 4).ceilToDouble()),
              getTitlesWidget: (value, meta) {
                final idx = value.round();
                if ((value - idx).abs() > 0.01 ||
                    idx < 0 ||
                    idx >= weights.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('M/d').format(weights[idx].measuredAt.toLocal()),
                    style: AppTypography.tabularNumbers(
                      AppTypography.label.copyWith(color: colors.textSecondary),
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
                final idx = spot.x.round().clamp(0, weights.length - 1);
                final dateStr = DateFormat(
                  'MM/dd',
                ).format(weights[idx].measuredAt.toLocal());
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
            isCurved: values.length > 2,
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
    );
  }
}

class _WeeklyVolumeCard extends StatelessWidget {
  const _WeeklyVolumeCard({
    required this.completedSessions,
    required this.totalVolumeKg,
    required this.weightUnit,
    required this.colors,
  });

  final List<WorkoutSession> completedSessions;
  final double totalVolumeKg;
  final WeightUnit weightUnit;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final weeklyMap = <DateTime, double>{};
    for (final session in completedSessions) {
      final local = session.startedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      final weekStart = day.subtract(Duration(days: local.weekday - 1));
      weeklyMap[weekStart] = (weeklyMap[weekStart] ?? 0) + session.totalVolume;
    }

    final sortedWeeks = weeklyMap.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final visibleWeeks = sortedWeeks.length > 8
        ? sortedWeeks.sublist(sortedWeeks.length - 8)
        : sortedWeeks;

    final maxDisplayVolume = visibleWeeks.isEmpty
        ? 100.0
        : visibleWeeks
              .map((e) => kgToDisplayWeight(e.value, weightUnit))
              .fold<double>(0.0, math.max);
    final maxY = maxDisplayVolume <= 0 ? 100.0 : maxDisplayVolume * 1.2;

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('每周训练量', style: AppTypography.cardTitle),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SummaryStatPill(
                  label: '累计训练量',
                  value: formatVolumeLabel(totalVolumeKg, weightUnit),
                  colors: colors,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SummaryStatPill(
                  label: '完成训练',
                  value: '${completedSessions.length} 次',
                  colors: colors,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (visibleWeeks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  '完成一次训练后展示每周容量走势',
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 170,
              child: BarChart(
                BarChartData(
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
                        reservedSize: 44,
                        getTitlesWidget: (value, meta) => Text(
                          NumberFormat.compact().format(value),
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
                        getTitlesWidget: (value, meta) {
                          final idx = value.round();
                          if (idx < 0 || idx >= visibleWeeks.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              DateFormat('M/d').format(visibleWeeks[idx].key),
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
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final week = visibleWeeks[group.x];
                        return BarTooltipItem(
                          '${DateFormat('M/d').format(week.key)} 周\n${rod.toY.toStringAsFixed(0)} ${weightUnit.name}',
                          AppTypography.tabularNumbers(
                            AppTypography.caption.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < visibleWeeks.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: kgToDisplayWeight(
                              visibleWeeks[i].value,
                              weightUnit,
                            ),
                            width: 16,
                            color: colors.accent,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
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

class _SummaryStatPill extends StatelessWidget {
  const _SummaryStatPill({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final String value;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.glassTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTypography.caption.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.tabularNumbers(
              AppTypography.cardTitle.copyWith(color: colors.accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrLeaderboardCard extends StatelessWidget {
  const _PrLeaderboardCard({
    required this.records,
    required this.namesById,
    required this.weightUnit,
    required this.colors,
  });

  final List<MapEntry<String, double>> records;
  final Map<String, String> namesById;
  final WeightUnit weightUnit;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.emoji_events_rounded, size: 18, color: colors.accent),
              const SizedBox(width: 8),
              Text('个人纪录（PR）', style: AppTypography.cardTitle),
            ],
          ),
          const SizedBox(height: 10),
          if (records.isEmpty)
            Text(
              '完成训练组后会在这里显示每个动作的最高重量。',
              semanticsLabel: '暂无个人纪录，完成训练组后显示最高重量',
              style: AppTypography.caption.copyWith(color: colors.textSecondary),
            )
          else
            for (var i = 0; i < records.length; i++) ...[
              if (i > 0) const Divider(height: 16),
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: (i < 3 ? colors.accent : colors.textSecondary)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: AppTypography.tabularNumbers(
                        AppTypography.label.copyWith(
                          color: i < 3 ? colors.accent : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      namesById[records[i].key] ?? records[i].key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatWeightLabel(records[i].value, weightUnit),
                    style: AppTypography.tabularNumbers(
                      AppTypography.bodyStrong.copyWith(color: colors.accent),
                    ),
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _RecentWeightsCard extends StatelessWidget {
  const _RecentWeightsCard({
    required this.weights,
    required this.weightUnit,
    required this.colors,
    required this.onTapMetric,
  });

  final List<BodyMetric> weights;
  final WeightUnit weightUnit;
  final AppColors colors;
  final ValueChanged<BodyMetric> onTapMetric;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            const ListTile(
              title: Text('最近体重记录'),
              subtitle: Text('点按记录可编辑或删除'),
            ),
            for (final metric in weights)
              ListTile(
                dense: true,
                title: Text(
                  formatWeightLabel(metric.value, weightUnit),
                  style: AppTypography.tabularNumbers(AppTypography.bodyStrong),
                ),
                subtitle: Text(
                  DateFormat(
                    'yyyy年MM月dd日',
                  ).format(metric.measuredAt.toLocal()),
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                trailing: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: colors.textSecondary,
                ),
                onTap: () => onTapMetric(metric),
              ),
          ],
        ),
      ),
    );
  }
}

class _EditBodyWeightDialog extends StatefulWidget {
  const _EditBodyWeightDialog({required this.existing, required this.unit});

  final BodyMetric existing;
  final WeightUnit unit;

  @override
  State<_EditBodyWeightDialog> createState() => _EditBodyWeightDialogState();
}

class _EditBodyWeightDialogState extends State<_EditBodyWeightDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: kgToDisplayWeight(
        widget.existing.value,
        widget.unit,
      ).toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('编辑体重'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: '体重（${widget.unit.name}）'),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () =>
                  Navigator.pop(context, widget.existing.copyWith(value: -1)),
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
            final parsed = double.tryParse(_controller.text.trim());
            if (parsed == null) return;
            final kg = displayWeightToKg(parsed, widget.unit);
            if (!kg.isFinite || kg <= 0 || kg > 500) return;
            Navigator.pop(
              context,
              widget.existing.copyWith(value: kg, unit: 'kg'),
            );
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
