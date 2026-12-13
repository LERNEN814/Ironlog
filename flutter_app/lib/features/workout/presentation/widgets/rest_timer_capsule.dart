// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/glass/iron_glass_surface.dart';
import '../../../../core/ui/motion/pressable_scale.dart';
import '../../../../core/ui/motion/rolling_text.dart';
import '../../application/rest_timer_controller.dart';

/// Floating Liquid Glass capsule displaying the wall-clock-anchored rest
/// countdown (`-30s` / `+30s` / skip / expandable presets).
class RestTimerCapsule extends ConsumerStatefulWidget {
  const RestTimerCapsule({super.key, this.onTapHeader});

  /// Optional extra callback when tapping the header area while compact.
  final VoidCallback? onTapHeader;

  @override
  ConsumerState<RestTimerCapsule> createState() => _RestTimerCapsuleState();
}

class _RestTimerCapsuleState extends ConsumerState<RestTimerCapsule> {
  static const List<int> _presetSeconds = <int>[60, 90, 120, 150, 180];

  bool _expanded = false;

  String _formatCountdown(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = safe ~/ 60;
    final seconds = safe % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final restState = ref.watch(restTimerProvider);
    if (!restState.isActive) {
      return const SizedBox.shrink();
    }

    final colors = AppColors.of(context);
    final controller = ref.read(restTimerProvider.notifier);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final formatted = _formatCountdown(restState.remainingSeconds);

    return IronGlassSurface(
      tier: IronGlassTier.floating,
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: restState.progress,
              minHeight: 4,
              backgroundColor: colors.textSecondary.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _expanded = !_expanded);
                    widget.onTapHeader?.call();
                  },
                  child: Row(
                    children: [
                      Icon(
                        restState.isPaused
                            ? Icons.pause_circle_outline_rounded
                            : Icons.timer_outlined,
                        size: 18,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    '组间休息',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.label.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  _expanded
                                      ? Icons.keyboard_arrow_down_rounded
                                      : Icons.keyboard_arrow_up_rounded,
                                  size: 14,
                                  color: colors.textSecondary,
                                ),
                              ],
                            ),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: RollingText(
                                formatted,
                                countsDown: true,
                                style: AppTypography.tabularNumbers(
                                  AppTypography.sectionTitle.copyWith(
                                    color: colors.accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _CapsuleStepButton(
                label: '-30s',
                colors: colors,
                onTap: () {
                  HapticFeedback.selectionClick();
                  controller.adjustSeconds(-30);
                },
              ),
              const SizedBox(width: 6),
              _CapsuleStepButton(
                label: '+30s',
                colors: colors,
                onTap: () {
                  HapticFeedback.selectionClick();
                  controller.adjustSeconds(30);
                },
              ),
              const SizedBox(width: 2),
              Tooltip(
                message: '跳过休息',
                child: TextButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    controller.skip();
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(40, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: colors.textSecondary,
                  ),
                  child: const Text('跳过'),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final preset in _presetSeconds)
                                    _PresetChip(
                                      seconds: preset,
                                      selected:
                                          restState.totalSeconds == preset,
                                      colors: colors,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        controller.setDuration(preset);
                                      },
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                controller.togglePause();
                              },
                              icon: Icon(
                                restState.isPaused
                                    ? Icons.play_arrow_rounded
                                    : Icons.pause_rounded,
                                size: 18,
                              ),
                              label: Text(restState.isPaused ? '继续' : '暂停'),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _CapsuleStepButton extends StatelessWidget {
  const _CapsuleStepButton({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: colors.accent.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.accent.withValues(alpha: 0.28)),
        ),
        child: Text(
          label,
          style: AppTypography.tabularNumbers(
            AppTypography.caption.copyWith(
              color: colors.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.seconds,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final int seconds;
  final bool selected;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? colors.accent.withValues(alpha: 0.2)
              : colors.cardSurface.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? colors.accent : colors.cardBorder,
          ),
        ),
        child: Text(
          '${seconds}s',
          style: AppTypography.tabularNumbers(
            AppTypography.caption.copyWith(
              color: selected ? colors.accent : colors.textPrimary,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
