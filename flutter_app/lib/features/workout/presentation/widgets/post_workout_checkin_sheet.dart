// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/models/domain_enums.dart';
import '../../../../core/models/workout_session.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/glass/glass_card.dart';
import '../../../../core/ui/glass/glass_sheet.dart';
import '../../../../core/ui/motion/chromatic_bloom_text.dart';
import '../../../../core/ui/motion/iron_haptics.dart';
import '../../../../core/ui/motion/pressable_scale.dart';
import '../../../analytics/domain/personal_records.dart';
import '../../../exercises/presentation/exercise_localization.dart';
import '../../application/weight_utils.dart';

typedef PostWorkoutSaveCallback = Future<WorkoutSession> Function({
  int? sleepQuality,
  int? energyLevel,
  String? notes,
  String? routineName,
});

/// Presents [PostWorkoutCheckinSheet] inside a Liquid Glass modal sheet and
/// returns `true` when the workout has been persisted.
Future<bool> showPostWorkoutCheckinSheet({
  required BuildContext context,
  required List<WorkoutSession> priorSessions,
  required WeightUnit weightUnit,
  required Map<String, String> exerciseNamesById,
  required PostWorkoutSaveCallback onSubmit,
  int? initialSleepQuality,
  int? initialEnergyLevel,
  String? initialNotes,
}) async {
  var saved = false;
  await showIronGlassSheet<bool>(
    context: context,
    builder: (sheetContext) => PostWorkoutCheckinSheet(
      priorSessions: priorSessions,
      weightUnit: weightUnit,
      exerciseNamesById: exerciseNamesById,
      initialSleepQuality: initialSleepQuality,
      initialEnergyLevel: initialEnergyLevel,
      initialNotes: initialNotes,
      onSubmit:
          ({
            int? sleepQuality,
            int? energyLevel,
            String? notes,
            String? routineName,
          }) async {
            final session = await onSubmit(
              sleepQuality: sleepQuality,
              energyLevel: energyLevel,
              notes: notes,
              routineName: routineName,
            );
            saved = true;
            return session;
          },
    ),
  );
  return saved;
}

/// Modal check-in sheet capturing 1-5 sleep quality, 1-5 energy level, optional
/// session notes, optional split-template creation, and post-save PR summary.
class PostWorkoutCheckinSheet extends StatefulWidget {
  const PostWorkoutCheckinSheet({
    super.key,
    required this.priorSessions,
    required this.weightUnit,
    required this.exerciseNamesById,
    required this.onSubmit,
    this.initialSleepQuality,
    this.initialEnergyLevel,
    this.initialNotes,
  });

  final List<WorkoutSession> priorSessions;
  final WeightUnit weightUnit;
  final Map<String, String> exerciseNamesById;
  final PostWorkoutSaveCallback onSubmit;
  final int? initialSleepQuality;
  final int? initialEnergyLevel;
  final String? initialNotes;

  @override
  State<PostWorkoutCheckinSheet> createState() =>
      _PostWorkoutCheckinSheetState();
}

class _PostWorkoutCheckinSheetState extends State<PostWorkoutCheckinSheet> {
  static const List<({int score, String label})> _sleepChoices = [
    (score: 1, label: '很差'),
    (score: 2, label: '较差'),
    (score: 3, label: '一般'),
    (score: 4, label: '良好'),
    (score: 5, label: '极佳'),
  ];

  static const List<({int score, String label})> _energyChoices = [
    (score: 1, label: '疲惫'),
    (score: 2, label: '偏低'),
    (score: 3, label: '正常'),
    (score: 4, label: '充沛'),
    (score: 5, label: '爆棚'),
  ];

  late final TextEditingController _notesController;
  late final TextEditingController _routineNameController;
  int? _sleepQuality;
  int? _energyLevel;
  bool _saveAsRoutine = false;
  String? _routineError;
  String? _submitError;
  bool _saving = false;
  WorkoutSession? _savedSession;

  @override
  void initState() {
    super.initState();
    _sleepQuality = widget.initialSleepQuality;
    _energyLevel = widget.initialEnergyLevel;
    _notesController = TextEditingController(text: widget.initialNotes ?? '');
    _routineNameController = TextEditingController();
  }

  @override
  void dispose() {
    _notesController.dispose();
    _routineNameController.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool includeRatings}) async {
    if (_saving) return;

    String? routineName;
    if (_saveAsRoutine) {
      final trimmed = _routineNameController.text.trim();
      if (trimmed.isEmpty) {
        setState(() => _routineError = '请输入分化计划名称');
        return;
      }
      routineName = trimmed;
    }

    setState(() {
      _saving = true;
      _routineError = null;
      _submitError = null;
    });

    final trimmedNotes = _notesController.text.trim();
    try {
      final saved = await widget.onSubmit(
        sleepQuality: includeRatings ? _sleepQuality : null,
        energyLevel: includeRatings ? _energyLevel : null,
        notes: trimmedNotes.isEmpty ? null : trimmedNotes,
        routineName: routineName,
      );

      if (!mounted) return;
      final weightPrs = detectNewWeightPrs(
        session: saved,
        priorSessions: widget.priorSessions,
      );
      final oneRmPrs = detectNewOneRmPrs(
        session: saved,
        priorSessions: widget.priorSessions,
      );
      if (weightPrs.isNotEmpty || oneRmPrs.isNotEmpty) {
        IronHaptics.prBreakthrough();
      } else {
        IronHaptics.commit();
      }
      setState(() {
        _saving = false;
        _savedSession = saved;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _submitError = '保存失败，请重试。');
      }
    } finally {
      if (mounted && _savedSession == null) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: _savedSession == null
          ? _buildCheckinForm(context)
          : _buildSummaryView(context, _savedSession!),
    );
  }

  Widget _buildCheckinForm(BuildContext context) {
    final colors = AppColors.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('完练自评与总结', style: AppTypography.sectionTitle),
                          const SizedBox(height: 2),
                          Text(
                            '记录状态有助于回顾恢复情况与力量波动',
                            style: AppTypography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '返回训练',
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('睡眠质量', style: AppTypography.cardTitle),
                const SizedBox(height: 8),
                _RatingSelectorRow(
                  keyPrefix: 'sleep-rating',
                  choices: _sleepChoices,
                  selected: _sleepQuality,
                  accentColor: colors.recoveryLow,
                  onSelect: (score) => setState(() => _sleepQuality = score),
                ),
                const SizedBox(height: 14),
                Text('精力状态', style: AppTypography.cardTitle),
                const SizedBox(height: 8),
                _RatingSelectorRow(
                  keyPrefix: 'energy-rating',
                  choices: _energyChoices,
                  selected: _energyLevel,
                  accentColor: colors.accent,
                  onSelect: (score) => setState(() => _energyLevel = score),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '训练备注（可选）',
                    hintText: '记录今天的状态、动作感受或注意事项',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('保存为分化计划'),
                    subtitle: const Text('之后可在首页与训练页一键开练'),
                    value: _saveAsRoutine,
                    onChanged: (value) => setState(() {
                      _saveAsRoutine = value;
                      if (!value) _routineError = null;
                    }),
                  ),
                ),
                if (_saveAsRoutine) ...[
                  const SizedBox(height: 6),
                  TextField(
                    key: const ValueKey('checkin-routine-name'),
                    controller: _routineNameController,
                    decoration: InputDecoration(
                      labelText: '分化计划名称',
                      hintText: '例如：推日训练',
                      errorText: _routineError,
                      isDense: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_submitError != null) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _submitError!,
                    textAlign: TextAlign.center,
                    style: AppTypography.caption.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
              FilledButton(
                onPressed: _saving ? null : () => _submit(includeRatings: true),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                child: Text(_saving ? '保存中...' : '完成并保存'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _saving
                    ? null
                    : () => _submit(includeRatings: false),
                child: Text(
                  '跳过评分直接保存',
                  style: AppTypography.body.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryView(BuildContext context, WorkoutSession session) {
    final colors = AppColors.of(context);
    final completedSets = session.sets.where((set) => set.completed).length;
    final volumeText = formatVolumeLabel(
      session.totalVolume,
      widget.weightUnit,
    );
    final weightPrs = detectNewWeightPrs(
      session: session,
      priorSessions: widget.priorSessions,
    );
    final oneRmPrs = detectNewOneRmPrs(
      session: session,
      priorSessions: widget.priorSessions,
    );
    final prExerciseIds = <String>{...weightPrs, ...oneRmPrs.keys};

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colors.recoveryLow.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.celebration_rounded,
                        color: colors.recoveryLow,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ChromaticBloomText(
                            '训练已完成',
                            style: AppTypography.sectionTitle,
                          ),
                          Text(
                            '已安全写入本地训练日志',
                            style: AppTypography.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        borderRadius: BorderRadius.circular(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '总容量',
                              style: AppTypography.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              volumeText,
                              style: AppTypography.tabularNumbers(
                                AppTypography.sectionTitle.copyWith(
                                  color: colors.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        borderRadius: BorderRadius.circular(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '完成组数',
                              style: AppTypography.caption.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$completedSets 组',
                              style: AppTypography.tabularNumbers(
                                AppTypography.sectionTitle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (session.sleepQuality != null ||
                    session.energyLevel != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (session.sleepQuality != null)
                        _SummaryPill(
                          label: '睡眠 ${session.sleepQuality}/5',
                          color: colors.recoveryLow,
                        ),
                      if (session.energyLevel != null)
                        _SummaryPill(
                          label: '精力 ${session.energyLevel}/5',
                          color: colors.accent,
                        ),
                    ],
                  ),
                ],
                if (prExerciseIds.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  ChromaticBloomText(
                    '新个人纪录 (PR)',
                    style: AppTypography.cardTitle,
                    accentColor: colors.recoveryMid,
                    showShimmerBars: true,
                  ),
                  const SizedBox(height: 8),
                  for (final id in prExerciseIds)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  weightPrs.contains(id)
                                      ? Icons.emoji_events_rounded
                                      : Icons.auto_graph_rounded,
                                  color: weightPrs.contains(id)
                                      ? colors.recoveryMid
                                      : colors.accent,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _exerciseDisplayName(id),
                                    style: AppTypography.bodyStrong,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (weightPrs.contains(id))
                                  _SummaryPill(
                                    label: '绝对重量 PR',
                                    color: colors.recoveryMid,
                                  ),
                                if (oneRmPrs[id] case final estimate?)
                                  _SummaryPill(
                                    label:
                                        '新推算 1RM PR · ${formatWeightLabel(estimate.compositeKg, widget.weightUnit)}',
                                    color: colors.accent,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.accent,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
            ),
            child: const Text('回到训练页'),
          ),
        ),
      ],
    );
  }

  String _exerciseDisplayName(String exerciseId) {
    final raw = widget.exerciseNamesById[exerciseId] ?? exerciseId;
    return localizedExerciseName(raw);
  }
}

class _RatingSelectorRow extends StatelessWidget {
  const _RatingSelectorRow({
    required this.keyPrefix,
    required this.choices,
    required this.selected,
    required this.accentColor,
    required this.onSelect,
  });

  final String keyPrefix;
  final List<({int score, String label})> choices;
  final int? selected;
  final Color accentColor;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        for (var i = 0; i < choices.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: PressableScale(
              key: ValueKey('$keyPrefix-${choices[i].score}'),
              onTap: () {
                HapticFeedback.selectionClick();
                onSelect(choices[i].score);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected == choices[i].score
                      ? accentColor.withValues(alpha: 0.18)
                      : colors.cardSurface.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected == choices[i].score
                        ? accentColor
                        : colors.cardBorder,
                    width: selected == choices[i].score ? 1.5 : 1.0,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${choices[i].score}',
                      style: AppTypography.tabularNumbers(
                        AppTypography.cardTitle.copyWith(
                          color: selected == choices[i].score
                              ? accentColor
                              : colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      choices[i].label,
                      style: AppTypography.label.copyWith(
                        color: selected == choices[i].score
                            ? accentColor
                            : colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTypography.tabularNumbers(
          AppTypography.caption.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
