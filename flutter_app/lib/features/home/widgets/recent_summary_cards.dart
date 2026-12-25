import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/models/body_metric.dart';
import '../../../core/models/domain_enums.dart';
import '../../../core/models/workout_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/motion/rolling_text.dart';

const double _kgToLb = 2.2046226218;

double _displayWeight(double kg, WeightUnit unit) =>
    unit == WeightUnit.lb ? kg * _kgToLb : kg;

/// Displays recent completed workouts and a body-weight sparkline card on Home.
class RecentSummaryCards extends StatelessWidget {
  const RecentSummaryCards({
    super.key,
    required this.recentSessions,
    this.unfinishedSessions = const <WorkoutSession>[],
    required this.weightMetrics,
    required this.weightUnit,
    this.onTapBodyWeight,
    this.onTapSession,
    this.onResumeSession,
  });

  final List<WorkoutSession> recentSessions;
  final List<WorkoutSession> unfinishedSessions;
  final List<BodyMetric> weightMetrics;
  final WeightUnit weightUnit;
  final VoidCallback? onTapBodyWeight;
  final ValueChanged<WorkoutSession>? onTapSession;
  final ValueChanged<WorkoutSession>? onResumeSession;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RecentWorkoutsCard(
          sessions: recentSessions,
          unfinishedSessions: unfinishedSessions,
          weightUnit: weightUnit,
          colors: colors,
          onTapSession: onTapSession,
          onResumeSession: onResumeSession,
        ),
        const SizedBox(height: 12),
        _BodyWeightSparklineCard(
          weightMetrics: weightMetrics,
          weightUnit: weightUnit,
          colors: colors,
          onTap: onTapBodyWeight,
        ),
      ],
    );
  }
}

class _RecentWorkoutsCard extends StatelessWidget {
  const _RecentWorkoutsCard({
    required this.sessions,
    required this.unfinishedSessions,
    required this.weightUnit,
    required this.colors,
    this.onTapSession,
    this.onResumeSession,
  });

  final List<WorkoutSession> sessions;
  final List<WorkoutSession> unfinishedSessions;
  final WeightUnit weightUnit;
  final AppColors colors;
  final ValueChanged<WorkoutSession>? onTapSession;
  final ValueChanged<WorkoutSession>? onResumeSession;

  @override
  Widget build(BuildContext context) {
    final unfinished = unfinishedSessions.take(2).toList(growable: false);
    final completedLimit = (3 - unfinished.length).clamp(1, 3);
    final items = <WorkoutSession>[
      ...unfinished,
      ...sessions.take(completedLimit),
    ];

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history_rounded, size: 18, color: colors.accent),
              const SizedBox(width: 8),
              Text('最近训练', style: AppTypography.cardTitle),
              const Spacer(),
              if (items.isNotEmpty)
                Text(
                  '最近 ${items.length} 场',
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Text(
              '暂无训练记录，点击上方即可开始第一场训练。',
              style: AppTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            )
          else
            for (var index = 0; index < items.length; index++) ...[
              if (index > 0) const Divider(height: 18),
              _RecentSessionRow(
                session: items[index],
                weightUnit: weightUnit,
                colors: colors,
                onResume: items[index].isUnfinished && onResumeSession != null
                    ? () => onResumeSession!(items[index])
                    : null,
                onTap: items[index].isUnfinished
                    ? (onResumeSession == null
                          ? null
                          : () => onResumeSession!(items[index]))
                    : (onTapSession == null
                          ? null
                          : () => onTapSession!(items[index])),
              ),
            ],
        ],
      ),
    );
  }
}

class _RecentSessionRow extends StatelessWidget {
  const _RecentSessionRow({
    required this.session,
    required this.weightUnit,
    required this.colors,
    this.onTap,
    this.onResume,
  });

  final WorkoutSession session;
  final WeightUnit weightUnit;
  final AppColors colors;
  final VoidCallback? onTap;
  final VoidCallback? onResume;

  @override
  Widget build(BuildContext context) {
    final completedSets = session.sets.where((set) => set.completed).length;
    final totalSets = session.sets.length;
    final displayVolume = _displayWeight(session.totalVolume, weightUnit);
    final dateText = DateFormat(
      'MM月dd日 · HH:mm',
    ).format(session.startedAt.toLocal());
    final durationMinutes = session.endedAt
        ?.difference(session.startedAt)
        .inMinutes;
    final metaParts = <String>[
      if (session.isUnfinished)
        '$completedSets/$totalSets 组'
      else
        '$completedSets 组',
      if (durationMinutes != null && durationMinutes > 0) '$durationMinutes 分钟',
      '${displayVolume.toStringAsFixed(0)} ${weightUnit.name}',
    ];

    final row = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      dateText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyStrong,
                    ),
                  ),
                  if (session.isUnfinished) ...[
                    const SizedBox(width: 6),
                    _MiniBadge(
                      label: session.isInProgress ? '进行中 · 已自动保存' : '已暂停',
                      color: colors.recoveryMid,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                metaParts.join(' · '),
                style: AppTypography.tabularNumbers(
                  AppTypography.caption.copyWith(color: colors.textSecondary),
                ),
              ),
              if (session.sleepQuality != null ||
                  session.energyLevel != null) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (session.sleepQuality != null)
                      _MiniBadge(
                        label: '睡眠 ${session.sleepQuality}/5',
                        color: colors.recoveryLow,
                      ),
                    if (session.energyLevel != null)
                      _MiniBadge(
                        label: '精力 ${session.energyLevel}/5',
                        color: colors.accent,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (onResume != null) ...[
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            key: Key('recent-resume-${session.id}'),
            onPressed: onResume,
            icon: const Icon(Icons.play_arrow_rounded, size: 16),
            label: const Text('继续训练'),
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent.withValues(alpha: 0.16),
              foregroundColor: colors.accent,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
          ),
        ] else if (onTap != null)
          Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
      ],
    );

    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: row,
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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

class _BodyWeightSparklineCard extends StatelessWidget {
  const _BodyWeightSparklineCard({
    required this.weightMetrics,
    required this.weightUnit,
    required this.colors,
    this.onTap,
  });

  final List<BodyMetric> weightMetrics;
  final WeightUnit weightUnit;
  final AppColors colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sorted = [...weightMetrics]
      ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final latest = sorted.isNotEmpty ? sorted.last : null;
    final previous = sorted.length >= 2 ? sorted[sorted.length - 2] : null;

    final latestValue = latest == null
        ? null
        : _displayWeight(latest.value, weightUnit);
    final previousValue = previous == null
        ? null
        : _displayWeight(previous.value, weightUnit);
    final delta = (latestValue != null && previousValue != null)
        ? latestValue - previousValue
        : null;

    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.monitor_weight_outlined,
                size: 18,
                color: colors.accent,
              ),
              const SizedBox(width: 8),
              Text('体重趋势', style: AppTypography.cardTitle),
              const Spacer(),
              Icon(Icons.chevron_right_rounded, color: colors.textSecondary),
            ],
          ),
          const SizedBox(height: 10),
          if (latestValue == null)
            Text(
              '暂无体重记录，点击前往数据中心记录体重。',
              style: AppTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RollingText(
                      '${latestValue.toStringAsFixed(1)} ${weightUnit.name}',
                      style: AppTypography.tabularNumbers(
                        AppTypography.sectionTitle,
                      ),
                    ),
                    if (delta != null) ...[
                      const SizedBox(height: 4),
                      _MiniBadge(
                        label:
                            '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} ${weightUnit.name}',
                        color: delta <= 0
                            ? colors.recoveryLow
                            : colors.accent,
                      ),
                    ],
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: _SparklineChart(
                      metrics: sorted,
                      weightUnit: weightUnit,
                      accentColor: colors.accent,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _SparklineChart extends StatelessWidget {
  const _SparklineChart({
    required this.metrics,
    required this.weightUnit,
    required this.accentColor,
  });

  final List<BodyMetric> metrics;
  final WeightUnit weightUnit;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final tail = metrics.length > 14
        ? metrics.sublist(metrics.length - 14)
        : metrics;
    final values = tail
        .map((m) => _displayWeight(m.value, weightUnit))
        .toList(growable: false);
    final spots = values.length == 1
        ? <FlSpot>[FlSpot(0, values.first), FlSpot(1, values.first)]
        : <FlSpot>[
            for (var i = 0; i < values.length; i++)
              FlSpot(i.toDouble(), values[i]),
          ];

    var minY = values.reduce(math.min);
    var maxY = values.reduce(math.max);
    if ((maxY - minY).abs() < 0.5) {
      minY -= 1.0;
      maxY += 1.0;
    } else {
      final pad = (maxY - minY) * 0.2;
      minY -= pad;
      maxY += pad;
    }

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(1, spots.length - 1).toDouble(),
        minY: minY,
        maxY: maxY,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: accentColor,
            barWidth: 2.6,
            dotData: FlDotData(show: values.length <= 6),
            belowBarData: BarAreaData(
              show: true,
              color: accentColor.withValues(alpha: 0.14),
            ),
          ),
        ],
      ),
    );
  }
}
