// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../glass/iron_glass_surface.dart';
import 'iron_haptics.dart';
import 'iron_springs.dart';

/// One option inside [GlideOptionSelector].
class GlideOption<T> {
  const GlideOption({
    required this.value,
    required this.label,
    this.key,
  });

  final T value;
  final String label;
  final Key? key;
}

/// Concentric-radius spring-gliding segmented pill selector inspired by
/// Neon Motion UI's `GlideOptionSelector`.
///
/// Enforces concentric corner geometry (`innerRadius = outerRadius - inset`),
/// supports both tap and horizontal finger-scrub across stops, and animates
/// with [IronSprings.selectorGlide] (`stiffness 220, dampingRatio 0.78`).
class GlideOptionSelector<T> extends StatefulWidget {
  const GlideOptionSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 42,
    this.outerRadius = 24,
    this.inset = 4,
    this.floatingGlass = false,
    this.compact = false,
  });

  final List<GlideOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final double outerRadius;
  final double inset;
  final bool floatingGlass;
  final bool compact;

  @override
  State<GlideOptionSelector<T>> createState() => _GlideOptionSelectorState<T>();
}

class _GlideOptionSelectorState<T> extends State<GlideOptionSelector<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pillController;
  bool _disableAnimations = false;
  bool _isScrubbing = false;

  int get _selectedIndex {
    final idx = widget.options.indexWhere((o) => o.value == widget.selected);
    return idx < 0 ? 0 : idx;
  }

  @override
  void initState() {
    super.initState();
    _pillController = AnimationController.unbounded(
      value: _selectedIndex.toDouble(),
      vsync: this,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations) {
      _pillController.value = _selectedIndex.toDouble();
    }
  }

  @override
  void didUpdateWidget(covariant GlideOptionSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isScrubbing) return;
    _animateTo(_selectedIndex.toDouble());
  }

  @override
  void dispose() {
    _pillController.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    if ((_pillController.value - target).abs() < 1e-4) return;
    if (_disableAnimations) {
      _pillController.value = target;
      return;
    }
    _pillController.animateWith(
      SpringSimulation(
        IronSprings.selectorGlide,
        _pillController.value,
        target,
        0.0,
      ),
    );
  }

  void _selectIndex(int index) {
    if (widget.options.isEmpty) return;
    final clamped = index.clamp(0, widget.options.length - 1);
    final option = widget.options[clamped];
    if (option.value != widget.selected) {
      IronHaptics.selection();
      widget.onChanged(option.value);
    }
    _animateTo(clamped.toDouble());
  }

  void _handleScrub(double localX, double totalWidth) {
    if (widget.options.length <= 1 || totalWidth <= 0) return;
    final slotWidth = totalWidth / widget.options.length;
    final raw = ((localX - slotWidth * 0.5) / slotWidth).clamp(
      0.0,
      (widget.options.length - 1).toDouble(),
    );
    _pillController.value = raw;
    final nearest = raw.round().clamp(0, widget.options.length - 1);
    if (widget.options[nearest].value != widget.selected) {
      IronHaptics.selection();
      widget.onChanged(widget.options[nearest].value);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.options.isEmpty) return const SizedBox.shrink();

    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeIndex = _selectedIndex;
    final outerRadius = BorderRadius.circular(widget.outerRadius);
    final innerRadius = BorderRadius.circular(
      (widget.outerRadius - widget.inset).clamp(6.0, widget.outerRadius),
    );

    final trackBody = SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth;
          final slotWidth = maxWidth / widget.options.length;

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (details) {
              _isScrubbing = true;
              _handleScrub(details.localPosition.dx, maxWidth);
            },
            onHorizontalDragUpdate: (details) {
              _handleScrub(details.localPosition.dx, maxWidth);
            },
            onHorizontalDragEnd: (_) {
              _isScrubbing = false;
              _animateTo(_selectedIndex.toDouble());
            },
            onHorizontalDragCancel: () {
              _isScrubbing = false;
              _animateTo(_selectedIndex.toDouble());
            },
            child: Stack(
              children: [
                AnimatedBuilder(
                  animation: _pillController,
                  builder: (context, _) {
                    final pos = _pillController.value.clamp(
                      0.0,
                      (widget.options.length - 1).toDouble(),
                    );
                    return Positioned(
                      left: pos * slotWidth,
                      top: 0,
                      bottom: 0,
                      width: slotWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(
                            alpha: isDark ? 0.24 : 0.16,
                          ),
                          borderRadius: innerRadius,
                          border: Border.all(
                            color: colors.accent.withValues(
                              alpha: isDark ? 0.72 : 0.48,
                            ),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: colors.accent.withValues(
                                alpha: isDark ? 0.22 : 0.10,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                Row(
                  children: [
                    for (var i = 0; i < widget.options.length; i++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == activeIndex,
                          label: widget.options[i].label,
                          child: InkWell(
                            key: widget.options[i].key,
                            borderRadius: innerRadius,
                            onTap: () => _selectIndex(i),
                            child: Center(
                              child: AnimatedDefaultTextStyle(
                                duration: _disableAnimations
                                    ? Duration.zero
                                    : const Duration(milliseconds: 180),
                                style:
                                    (widget.compact
                                            ? AppTypography.caption
                                            : AppTypography.bodyStrong)
                                        .copyWith(
                                          fontSize: widget.compact ? 12.5 : 13,
                                          fontWeight: i == activeIndex
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: i == activeIndex
                                              ? colors.accent
                                              : colors.textSecondary,
                                        ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Text(
                                    widget.options[i].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    if (widget.floatingGlass) {
      return IronGlassSurface(
        tier: IronGlassTier.floating,
        borderRadius: outerRadius,
        padding: EdgeInsets.all(widget.inset),
        child: trackBody,
      );
    }

    return Container(
      padding: EdgeInsets.all(widget.inset),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : colors.cardSurface.withValues(alpha: 0.85),
        borderRadius: outerRadius,
        border: Border.all(color: colors.cardBorder, width: 1),
      ),
      child: trackBody,
    );
  }
}
