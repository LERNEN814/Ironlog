// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/models/domain_enums.dart';
import '../../../../core/models/exercise_set.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/glass/glass_card.dart';
import '../../../../core/ui/glass/glass_sheet.dart';
import '../../../../core/ui/motion/pressable_scale.dart';
import '../../application/weight_utils.dart';

/// Interactive workout set row built on [GlassCard] (`IronGlassTier.card`).
///
/// Handles `SetType` cycling (`W / N / D / F`), unit-aware weight display
/// (including optional per-side `×2` mode), canonical `kg` persistence,
/// GymMane-style swipe left to delete / swipe right to duplicate, rep input,
/// optional RPE selection, live PR badge, and completion toggle.
class SetRowCard extends StatefulWidget {
  const SetRowCard({
    super.key,
    required this.index,
    required this.set,
    required this.weightUnit,
    required this.onChanged,
    required this.onCompletedChanged,
    this.isPr = false,
    this.canDelete = false,
    this.onDelete,
    this.onDuplicate,
  });

  final int index;
  final ExerciseSet set;
  final WeightUnit weightUnit;
  final ValueChanged<ExerciseSet> onChanged;
  final ValueChanged<bool> onCompletedChanged;
  final bool isPr;
  final bool canDelete;
  final VoidCallback? onDelete;
  final VoidCallback? onDuplicate;

  @override
  State<SetRowCard> createState() => _SetRowCardState();
}

class _SetRowCardState extends State<SetRowCard> {
  static const List<SetType> _cycleOrder = <SetType>[
    SetType.working,
    SetType.warmup,
    SetType.drop,
    SetType.failure,
  ];
  static const List<double> _rpeOptions = <double>[
    6.0,
    6.5,
    7.0,
    7.5,
    8.0,
    8.5,
    9.0,
    9.5,
    10.0,
  ];

  late final TextEditingController _weightController;
  late final TextEditingController _repsController;
  late final FocusNode _weightFocusNode;
  late final FocusNode _repsFocusNode;
  double _swipeProgress = 0.0;
  DismissDirection _swipeDirection = DismissDirection.none;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: formatEditableWeight(widget.set.weight, widget.weightUnit),
    );
    _repsController = TextEditingController(
      text: widget.set.reps > 0 ? '${widget.set.reps}' : '',
    );
    _weightFocusNode = FocusNode();
    _repsFocusNode = FocusNode();
  }

  @override
  void didUpdateWidget(covariant SetRowCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final unitChanged = oldWidget.weightUnit != widget.weightUnit;
    final idChanged = oldWidget.set.id != widget.set.id;
    final currentEntered = double.tryParse(_weightController.text.trim());
    final currentAsKg = currentEntered == null
        ? 0.0
        : displayWeightToKg(currentEntered, widget.weightUnit);
    final weightChangedExternally =
        !_weightFocusNode.hasFocus &&
        (widget.set.weight - currentAsKg).abs() > 1e-4;

    if (idChanged || unitChanged || weightChangedExternally) {
      final nextText = formatEditableWeight(
        widget.set.weight,
        widget.weightUnit,
      );
      if (_weightController.text != nextText) {
        _weightController.value = TextEditingValue(
          text: nextText,
          selection: TextSelection.collapsed(offset: nextText.length),
        );
      }
    }

    final currentReps = int.tryParse(_repsController.text.trim()) ?? 0;
    final repsChangedExternally =
        !_repsFocusNode.hasFocus && widget.set.reps != currentReps;
    if (idChanged || repsChangedExternally) {
      final nextRepsText = widget.set.reps > 0 ? '${widget.set.reps}' : '';
      if (_repsController.text != nextRepsText) {
        _repsController.value = TextEditingValue(
          text: nextRepsText,
          selection: TextSelection.collapsed(offset: nextRepsText.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    _weightFocusNode.dispose();
    _repsFocusNode.dispose();
    super.dispose();
  }

  void _cycleSetType() {
    HapticFeedback.selectionClick();
    final idx = _cycleOrder.indexOf(widget.set.setType);
    final next = _cycleOrder[(idx + 1) % _cycleOrder.length];
    widget.onChanged(widget.set.copyWith(setType: next));
  }

  ({String code, String label, Color color}) _setTypeStyle(
    SetType type,
    AppColors colors,
  ) {
    return switch (type) {
      SetType.warmup => (code: 'W', label: '热身', color: colors.recoveryMid),
      SetType.working => (code: 'N', label: '正式', color: colors.accent),
      SetType.drop => (code: 'D', label: '递减', color: colors.recoveryLow),
      SetType.failure => (code: 'F', label: '力竭', color: colors.recoveryHigh),
    };
  }

  Future<void> _pickRpe() async {
    HapticFeedback.selectionClick();
    final picked = await showIronGlassSheet<double?>(
      context: context,
      builder: (sheetContext) {
        final colors = AppColors.of(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('选择自感用力度 (RPE)', style: AppTypography.sectionTitle),
                  const Spacer(),
                  if (widget.set.rpe != null)
                    TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(-1.0),
                      child: const Text('清除'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final value in _rpeOptions)
                    ChoiceChip(
                      label: Text(
                        value % 1 == 0
                            ? value.toStringAsFixed(0)
                            : value.toStringAsFixed(1),
                      ),
                      selected: widget.set.rpe == value,
                      selectedColor: colors.accent.withValues(alpha: 0.2),
                      onSelected: (_) => Navigator.of(sheetContext).pop(value),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (!mounted || picked == null) return;
    if (picked < 0) {
      widget.onChanged(widget.set.copyWith(rpe: null));
    } else {
      widget.onChanged(widget.set.copyWith(rpe: picked));
    }
  }

  DismissDirection _resolveSwipeDirection() {
    final allowDelete = widget.canDelete && widget.onDelete != null;
    final allowDuplicate = widget.onDuplicate != null;
    if (allowDelete && allowDuplicate) return DismissDirection.horizontal;
    if (allowDuplicate) return DismissDirection.startToEnd;
    if (allowDelete) return DismissDirection.endToStart;
    return DismissDirection.none;
  }

  Widget _buildSwipeReveal({
    required Color color,
    required IconData icon,
    required String label,
    required Alignment alignment,
    required bool active,
  }) {
    final progress = active ? _swipeProgress.clamp(0.0, 1.0) : 0.0;
    final fillAlpha = 0.22 + 0.72 * progress;
    final scale = 0.86 + 0.14 * progress;
    final contentOpacity = (0.35 + 0.65 * progress).clamp(0.0, 1.0);
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: fillAlpha),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: alignment,
      child: Opacity(
        opacity: contentOpacity,
        child: Transform.scale(
          scale: scale,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: alignment == Alignment.centerLeft
                ? [
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: AppTypography.bodyStrong.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ]
                : [
                    Text(
                      label,
                      style: AppTypography.bodyStrong.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(icon, color: Colors.white, size: 20),
                  ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final typeMeta = _setTypeStyle(widget.set.setType, colors);
    final unitName = widget.weightUnit.name;
    final swipeDirection = _resolveSwipeDirection();

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
      child: Dismissible(
        key: ValueKey('set-dismiss-${widget.set.id}'),
        direction: swipeDirection,
        dismissThresholds: const <DismissDirection, double>{
          DismissDirection.startToEnd: 0.26,
          DismissDirection.endToStart: 0.34,
        },
        background: _buildSwipeReveal(
          color: const Color(0xFF22C55E),
          icon: Icons.content_copy_rounded,
          label: '复制本组',
          alignment: Alignment.centerLeft,
          active: _swipeDirection == DismissDirection.startToEnd,
        ),
        secondaryBackground: _buildSwipeReveal(
          color: const Color(0xFFEF4444),
          icon: Icons.delete_outline_rounded,
          label: '删除本组',
          alignment: Alignment.centerRight,
          active: _swipeDirection == DismissDirection.endToStart,
        ),
        onUpdate: (details) {
          final nextProgress = details.progress.clamp(0.0, 1.0);
          if ((_swipeProgress - nextProgress).abs() > 0.015 ||
              _swipeDirection != details.direction) {
            setState(() {
              _swipeProgress = nextProgress;
              _swipeDirection = details.direction;
            });
          }
        },
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            HapticFeedback.mediumImpact();
            widget.onDuplicate?.call();
            return false;
          }
          if (direction == DismissDirection.endToStart) {
            if (!widget.canDelete || widget.onDelete == null) return false;
            HapticFeedback.mediumImpact();
            return true;
          }
          return false;
        },
        onDismissed: (direction) {
          if (direction == DismissDirection.endToStart) {
            widget.onDelete?.call();
          }
        },
        child: GlassCard(
          borderRadius: BorderRadius.circular(18),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Tooltip(
                    message: '组类型：${typeMeta.label}（点击切换）',
                    child: PressableScale(
                      onTap: _cycleSetType,
                      child: Container(
                        width: 30,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: typeMeta.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: typeMeta.color.withValues(alpha: 0.36),
                          ),
                        ),
                        child: Text(
                          typeMeta.code,
                          style: AppTypography.bodyStrong.copyWith(
                            color: typeMeta.color,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _weightController,
                      focusNode: _weightFocusNode,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: AppTypography.tabularNumbers(
                        AppTypography.bodyStrong,
                      ),
                      decoration: InputDecoration(
                        labelText: widget.set.isPerSideWeight
                            ? '单边 $unitName'
                            : '重量 $unitName',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                      ),
                      onChanged: (value) {
                        final trimmed = value.trim();
                        if (trimmed.isEmpty) {
                          widget.onChanged(
                            widget.set.copyWith(
                              weight: 0,
                              unit: widget.weightUnit,
                            ),
                          );
                          return;
                        }
                        final parsed = double.tryParse(trimmed);
                        if (parsed == null || parsed < 0) return;
                        widget.onChanged(
                          widget.set.copyWith(
                            weight: displayWeightToKg(
                              parsed,
                              widget.weightUnit,
                            ),
                            unit: widget.weightUnit,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 56,
                    child: TextField(
                      controller: _repsController,
                      focusNode: _repsFocusNode,
                      keyboardType: TextInputType.number,
                      style: AppTypography.tabularNumbers(
                        AppTypography.bodyStrong,
                      ),
                      decoration: const InputDecoration(
                        labelText: '次数',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                      ),
                      onChanged: (value) {
                        final parsed = int.tryParse(value.trim());
                        if (parsed == null || parsed < 0) return;
                        widget.onChanged(widget.set.copyWith(reps: parsed));
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Semantics(
                    button: true,
                    checked: widget.set.completed,
                    label: widget.set.completed ? '取消完成本组' : '完成本组',
                    child: PressableScale(
                      key: ValueKey('set-check-${widget.set.id}'),
                      onTap: () =>
                          widget.onCompletedChanged(!widget.set.completed),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: widget.set.completed
                              ? colors.accent
                              : colors.canvas.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: widget.set.completed
                                ? colors.accent
                                : colors.textSecondary.withValues(alpha: 0.35),
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: widget.set.completed
                              ? Colors.white
                              : colors.textSecondary.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '第 ${widget.index + 1} 组 · ${typeMeta.label}',
                          style: AppTypography.tabularNumbers(
                            AppTypography.label.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        if (widget.set.isPerSideWeight && widget.set.weight > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '总重 ${formatWeightLabel(widget.set.effectiveWeight, widget.weightUnit)}',
                              style: AppTypography.tabularNumbers(
                                AppTypography.label.copyWith(
                                  color: colors.accent,
                                ),
                              ),
                            ),
                          ),
                        GestureDetector(
                          onTap: _pickRpe,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: widget.set.rpe != null
                                  ? colors.accent.withValues(alpha: 0.14)
                                  : colors.textSecondary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              widget.set.rpe != null
                                  ? 'RPE ${widget.set.rpe!.toStringAsFixed(widget.set.rpe! % 1 == 0 ? 0 : 1)}'
                                  : 'RPE',
                              style: AppTypography.tabularNumbers(
                                AppTypography.label.copyWith(
                                  color: widget.set.rpe != null
                                      ? colors.accent
                                      : colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (widget.isPr)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.recoveryMid.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colors.recoveryMid.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.emoji_events_rounded,
                                  size: 12,
                                  color: colors.recoveryMid,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'PR',
                                  style: AppTypography.label.copyWith(
                                    color: colors.recoveryMid,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.canDelete && widget.onDelete != null)
                    IconButton(
                      tooltip: '删除本组',
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      onPressed: widget.onDelete,
                      icon: Icon(
                        Icons.remove_circle_outline_rounded,
                        size: 17,
                        color: colors.textSecondary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
