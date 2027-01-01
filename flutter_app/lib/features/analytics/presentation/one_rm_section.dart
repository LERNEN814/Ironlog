import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/domain_enums.dart';
import '../../../core/models/exercise_template.dart';
import '../../../core/providers/derived_analytics_providers.dart';
import '../../../core/providers/settings_providers.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/ui/glass/glass_card.dart';
import '../../../core/ui/glass/glass_sheet.dart';
import '../../../core/ui/motion/entrance.dart';
import '../../../core/ui/motion/glide_option_selector.dart';
import '../../../core/ui/motion/rolling_text.dart';
import '../../exercises/data/exercise_dataset_loader.dart';
import '../../exercises/domain/exercise_search.dart';
import '../../exercises/presentation/exercise_localization.dart';
import '../../workout/application/exercise_ranking.dart';
import '../../workout/application/weight_utils.dart';
import '../domain/one_rm_calculator.dart';

enum _OneRmWindowPreset { all, month1, months6, year1, custom }

enum _CustomRangeUnit { months, years }

/// Multi-formula, volume-aware 1RM analytics center displaying time-windowed
/// peak/latest composite 1RM (`历史巅峰` / `1 个月` / `半年` / `1 年` / `自定义`),
/// confidence band, multi-set steady-state bonus, 5-formula breakdown, and
/// e1RM history trend chart.
class OneRmSection extends ConsumerStatefulWidget {
  const OneRmSection({super.key});

  @override
  ConsumerState<OneRmSection> createState() => _OneRmSectionState();
}

class _OneRmSectionState extends ConsumerState<OneRmSection> {
  String? _selectedExerciseId;
  bool _showLatestBreakdown = false;
  _OneRmWindowPreset _windowPreset = _OneRmWindowPreset.all;
  int _customAmount = 3;
  _CustomRangeUnit _customUnit = _CustomRangeUnit.months;

  DateTime? _computeCutoff(DateTime nowLocal) {
    return switch (_windowPreset) {
      _OneRmWindowPreset.all => null,
      _OneRmWindowPreset.month1 => _subtractCalendarMonths(nowLocal, 1),
      _OneRmWindowPreset.months6 => _subtractCalendarMonths(nowLocal, 6),
      _OneRmWindowPreset.year1 => _subtractCalendarMonths(nowLocal, 12),
      _OneRmWindowPreset.custom => _subtractCalendarMonths(
        nowLocal,
        _customUnit == _CustomRangeUnit.years
            ? _customAmount * 12
            : _customAmount,
      ),
    };
  }

  static DateTime _subtractCalendarMonths(DateTime anchor, int monthsBack) {
    final totalMonths = anchor.year * 12 + (anchor.month - 1) - monthsBack;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final lastDayOfMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final clampedDay = math.min(anchor.day, lastDayOfMonth);
    return DateTime(targetYear, targetMonth, clampedDay);
  }

  String _windowLabel() {
    return switch (_windowPreset) {
      _OneRmWindowPreset.all => '历史巅峰',
      _OneRmWindowPreset.month1 => '近 1 个月',
      _OneRmWindowPreset.months6 => '近半年',
      _OneRmWindowPreset.year1 => '近 1 年',
      _OneRmWindowPreset.custom =>
        _customUnit == _CustomRangeUnit.years
            ? '近 $_customAmount 年'
            : '近 $_customAmount 个月',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults;
    final baseLookup = ref.watch(exerciseLookupProvider);
    final allTimeSummariesById = ref.watch(allTimeOneRmSummariesProvider);
    final usageStats = ref.watch(exerciseUsageStatsProvider);

    final hasTalktoFit = baseLookup.keys.any((id) => id.startsWith('talktofit:'));
    final catalogById = <String, ExerciseTemplate>{
      for (final entry in baseLookup.entries)
        if (!hasTalktoFit ||
            (!entry.key.startsWith('exercise-dataset:') &&
                canonicalTalktoFitIdFor(entry.key) == entry.key) ||
            allTimeSummariesById.containsKey(entry.key))
          entry.key: entry.value,
    };

    // Ensure exercises present in completed sessions remain selectable even if
    // their template was deleted or came from an imported legacy backup.
    final now = DateTime.now().toUtc();
    for (final id in allTimeSummariesById.keys) {
      if (!catalogById.containsKey(id)) {
        final alias = legacyExerciseAliases[id];
        catalogById[id] =
            alias?.toFallbackTemplate() ??
            ExerciseTemplate(
              id: id,
              name: id,
              createdAt: now,
              updatedAt: now,
            );
      }
    }

    final effectivePinnedIds = canonicalPinnedIds(settings.pinnedExerciseIds);
    final rankedCatalog = rankExercisesForSelection(
      exercises: catalogById.values,
      pinnedIds: effectivePinnedIds,
      stats: usageStats,
    );

    final exercisesWithData = rankedCatalog
        .where((ex) => allTimeSummariesById.containsKey(ex.id))
        .toList(growable: false);

    final selectedId = _resolveSelectedId(
      rankedCatalog: rankedCatalog,
      exercisesWithData: exercisesWithData,
    );
    final selectedExercise = selectedId == null ? null : catalogById[selectedId];
    final allTimeSummary =
        selectedId == null ? null : allTimeSummariesById[selectedId];

    final cutoff = _computeCutoff(DateTime.now());
    final ExerciseOneRmSummary? summary;
    if (selectedId == null || allTimeSummary == null) {
      summary = null;
    } else if (cutoff == null) {
      summary = allTimeSummary;
    } else {
      final windowHistory = allTimeSummary.history
          .where((e) => !e.date.toLocal().isBefore(cutoff))
          .toList(growable: false);
      if (windowHistory.isEmpty) {
        summary = null;
      } else {
        var peak = windowHistory.first;
        for (var i = 1; i < windowHistory.length; i++) {
          if (windowHistory[i].compositeKg > peak.compositeKg) {
            peak = windowHistory[i];
          }
        }
        summary = ExerciseOneRmSummary(
          exerciseId: selectedId,
          peak: peak,
          latest: windowHistory.last,
          history: List<SessionOneRmEstimate>.unmodifiable(windowHistory),
        );
      }
    }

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
                summariesById: allTimeSummariesById,
                pinnedIds: effectivePinnedIds,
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
                  summariesById: allTimeSummariesById,
                  pinnedIds: effectivePinnedIds,
                  weightUnit: settings.weightUnit,
                ),
              ),
              const SizedBox(height: 10),
              _OneRmWindowSelector(
                preset: _windowPreset,
                customAmount: _customAmount,
                customUnit: _customUnit,
                colors: colors,
                onSelectPreset: (next) {
                  HapticFeedback.selectionClick();
                  if (next == _OneRmWindowPreset.custom) {
                    _openCustomWindowSheet();
                  } else {
                    setState(() {
                      _windowPreset = next;
                      _showLatestBreakdown = false;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              if (summary == null)
                _EmptyOneRmCard(
                  selectedExercise: selectedExercise,
                  allTimeSummary: allTimeSummary,
                  windowLabel: _windowPreset == _OneRmWindowPreset.all
                      ? null
                      : _windowLabel(),
                  weightUnit: settings.weightUnit,
                  colors: colors,
                  onResetWindow: _windowPreset == _OneRmWindowPreset.all
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _windowPreset = _OneRmWindowPreset.all;
                            _showLatestBreakdown = false;
                          });
                        },
                )
              else ...[
                _OneRmHeroCard(
                  summary: summary,
                  allTimePeakKg: allTimeSummary?.peak.compositeKg,
                  windowPreset: _windowPreset,
                  windowLabel: _windowLabel(),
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
    if (_selectedExerciseId != null) {
      if (rankedCatalog.any((ex) => ex.id == _selectedExerciseId)) {
        return _selectedExerciseId;
      }
      final canonical = canonicalTalktoFitIdFor(_selectedExerciseId!);
      if (canonical != _selectedExerciseId &&
          rankedCatalog.any((ex) => ex.id == canonical)) {
        return canonical;
      }
    }
    if (exercisesWithData.isNotEmpty) {
      return exercisesWithData.first.id;
    }
    if (rankedCatalog.isNotEmpty) {
      return rankedCatalog.first.id;
    }
    return null;
  }

  Future<void> _openCustomWindowSheet() async {
    final result =
        await showIronGlassSheet<({int amount, _CustomRangeUnit unit})>(
          context: context,
          builder: (_) => _CustomOneRmWindowSheet(
            initialAmount: _customAmount,
            initialUnit: _customUnit,
          ),
        );
    if (result != null && mounted) {
      setState(() {
        _customAmount = result.amount;
        _customUnit = result.unit;
        _windowPreset = _OneRmWindowPreset.custom;
        _showLatestBreakdown = false;
      });
    }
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

class _OneRmWindowSelector extends StatelessWidget {
  const _OneRmWindowSelector({
    required this.preset,
    required this.customAmount,
    required this.customUnit,
    required this.colors,
    required this.onSelectPreset,
  });

  final _OneRmWindowPreset preset;
  final int customAmount;
  final _CustomRangeUnit customUnit;
  final AppColors colors;
  final ValueChanged<_OneRmWindowPreset> onSelectPreset;

  @override
  Widget build(BuildContext context) {
    final customLabel = preset == _OneRmWindowPreset.custom
        ? (customUnit == _CustomRangeUnit.years
              ? '近 $customAmount 年'
              : '近 $customAmount 个月')
        : '自定义';

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in [
          (value: _OneRmWindowPreset.all, label: '历史巅峰'),
          (value: _OneRmWindowPreset.month1, label: '1 个月'),
          (value: _OneRmWindowPreset.months6, label: '半年'),
          (value: _OneRmWindowPreset.year1, label: '1 年'),
          (value: _OneRmWindowPreset.custom, label: customLabel),
        ])
          ChoiceChip(
            key: ValueKey('onerm-window-${item.value.name}'),
            label: Text(item.label),
            selected: preset == item.value,
            selectedColor: colors.accent.withValues(alpha: 0.18),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            side: BorderSide(
              color: preset == item.value ? colors.accent : colors.cardBorder,
            ),
            onSelected: (_) => onSelectPreset(item.value),
          ),
      ],
    );
  }
}

class _CustomOneRmWindowSheet extends StatefulWidget {
  const _CustomOneRmWindowSheet({
    required this.initialAmount,
    required this.initialUnit,
  });

  final int initialAmount;
  final _CustomRangeUnit initialUnit;

  @override
  State<_CustomOneRmWindowSheet> createState() =>
      _CustomOneRmWindowSheetState();
}

class _CustomOneRmWindowSheetState extends State<_CustomOneRmWindowSheet> {
  late final TextEditingController _amountController;
  late _CustomRangeUnit _unit;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _unit = widget.initialUnit;
    _amountController = TextEditingController(text: '${widget.initialAmount}');
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _apply() {
    final parsed = int.tryParse(_amountController.text.trim());
    if (parsed == null || parsed < 1 || parsed > 99) {
      setState(() => _errorText = '请输入 1 到 99 之间的整数');
      return;
    }
    Navigator.of(context).pop((amount: parsed, unit: _unit));
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final quickValues = _unit == _CustomRangeUnit.months
        ? const [2, 3, 9, 18]
        : const [2, 3, 5];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('自定义 1RM 时间范围', style: AppTypography.sectionTitle),
          const SizedBox(height: 12),
          GlideOptionSelector<_CustomRangeUnit>(
            height: 38,
            outerRadius: 20,
            inset: 3,
            options: const [
              GlideOption<_CustomRangeUnit>(
                value: _CustomRangeUnit.months,
                label: '按月',
              ),
              GlideOption<_CustomRangeUnit>(
                value: _CustomRangeUnit.years,
                label: '按年',
              ),
            ],
            selected: _unit,
            onChanged: (next) => setState(() {
              _unit = next;
              _errorText = null;
            }),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final presetValue in quickValues)
                ChoiceChip(
                  label: Text(
                    _unit == _CustomRangeUnit.months
                        ? '$presetValue 个月'
                        : '$presetValue 年',
                  ),
                  selected: _amountController.text.trim() == '$presetValue',
                  selectedColor: colors.accent.withValues(alpha: 0.18),
                  onSelected: (_) => setState(() {
                    _amountController.text = '$presetValue';
                    _errorText = null;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: _unit == _CustomRangeUnit.months
                  ? '最近月数（1-99）'
                  : '最近年数（1-99）',
              border: const OutlineInputBorder(),
              errorText: _errorText,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _apply,
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
            ),
            child: const Text('应用时间段'),
          ),
        ],
      ),
    );
  }
}

class _OneRmHeroCard extends StatelessWidget {
  const _OneRmHeroCard({
    required this.summary,
    required this.allTimePeakKg,
    required this.windowPreset,
    required this.windowLabel,
    required this.showLatest,
    required this.weightUnit,
    required this.colors,
    required this.onToggleSession,
  });

  final ExerciseOneRmSummary summary;
  final double? allTimePeakKg;
  final _OneRmWindowPreset windowPreset;
  final String windowLabel;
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
    final titleLabel = switch ((windowPreset, showLatest)) {
      (_OneRmWindowPreset.all, false) => '历史巅峰综合 1RM',
      (_OneRmWindowPreset.all, true) => '最近训练综合 1RM',
      (_, false) => '$windowLabel巅峰综合 1RM',
      (_, true) => '$windowLabel最近综合 1RM',
    };

    final deltaLabel = (sameSession || deltaDisplay.abs() < 0.05)
        ? '最近 ${latestDisplay.toStringAsFixed(1)} ${weightUnit.name} · 区间内最高'
        : '最近 ${latestDisplay.toStringAsFixed(1)} ${weightUnit.name} · 距区间巅峰 ${deltaDisplay.toStringAsFixed(1)} ${weightUnit.name}';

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
                  titleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
              if (!sameSession) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 118,
                  child: GlideOptionSelector<bool>(
                    height: 34,
                    outerRadius: 18,
                    inset: 3,
                    compact: true,
                    options: const [
                      GlideOption<bool>(value: false, label: '巅峰'),
                      GlideOption<bool>(value: true, label: '最近'),
                    ],
                    selected: showLatest,
                    onChanged: onToggleSession,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          RollingText(
            formatWeightLabel(activeEstimate.compositeKg, weightUnit),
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
          if (windowPreset != _OneRmWindowPreset.all &&
              allTimePeakKg != null) ...[
            const SizedBox(height: 4),
            Text(
              '历史总巅峰：${formatWeightLabel(allTimePeakKg!, weightUnit)}',
              style: AppTypography.tabularNumbers(
                AppTypography.label.copyWith(color: colors.textSecondary),
              ),
            ),
          ],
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
    required this.weightUnit,
    this.allTimeSummary,
    this.windowLabel,
    this.onResetWindow,
  });

  final ExerciseTemplate? selectedExercise;
  final ExerciseOneRmSummary? allTimeSummary;
  final String? windowLabel;
  final WeightUnit weightUnit;
  final AppColors colors;
  final VoidCallback? onResetWindow;

  @override
  Widget build(BuildContext context) {
    final hasOlderData = allTimeSummary != null && windowLabel != null;
    return GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.insights_rounded, size: 32, color: colors.accent),
          const SizedBox(height: 10),
          Text(
            hasOlderData
                ? '$windowLabel内暂无 1RM 记录'
                : (selectedExercise == null ? '暂无 1RM 分析数据' : '该动作暂无推算 1RM 记录'),
            style: AppTypography.cardTitle,
          ),
          const SizedBox(height: 6),
          Text(
            hasOlderData
                ? '历史总巅峰为 ${formatWeightLabel(allTimeSummary!.peak.compositeKg, weightUnit)}，可扩大时间段或返回历史巅峰。'
                : '完成包含有效重量与次数的非热身正式组后，这里会自动展示五算法综合 1RM 与走势曲线。',
            textAlign: TextAlign.center,
            style: AppTypography.caption.copyWith(color: colors.textSecondary),
          ),
          if (hasOlderData && onResetWindow != null) ...[
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: onResetWindow,
              child: const Text('查看历史巅峰'),
            ),
          ],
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
    final searched = searchExercises(
      candidates: widget.rankedCatalog,
      query: _query,
    );
    final withData = <ExerciseTemplate>[];
    final withoutData = <ExerciseTemplate>[];
    for (final ex in searched) {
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
