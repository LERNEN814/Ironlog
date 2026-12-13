// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../motion/iron_springs.dart';
import 'iron_glass_surface.dart';

/// Navigation item metadata for [GlassNavBar].
class GlassNavItem {
  const GlassNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Floating Liquid Glass capsule navigation bar with a spring-animated active
/// selection pill.
class GlassNavBar extends StatefulWidget {
  const GlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<GlassNavItem> items;

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pillController;
  bool _disableAnimations = false;

  int get _clampedIndex {
    if (widget.items.isEmpty) return 0;
    return widget.currentIndex.clamp(0, widget.items.length - 1);
  }

  @override
  void initState() {
    super.initState();
    _pillController = AnimationController.unbounded(
      value: _clampedIndex.toDouble(),
      vsync: this,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations) {
      _pillController.value = _clampedIndex.toDouble();
    }
  }

  @override
  void didUpdateWidget(covariant GlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _clampedIndex.toDouble();
    if ((_pillController.value - target).abs() < 1e-4) return;
    if (_disableAnimations) {
      _pillController.value = target;
      return;
    }
    _pillController.animateWith(
      SpringSimulation(
        IronSprings.interactive,
        _pillController.value,
        target,
        0.0,
      ),
    );
  }

  @override
  void dispose() {
    _pillController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeIndex = _clampedIndex;

    return IronGlassSurface(
      tier: IronGlassTier.floating,
      borderRadius: BorderRadius.circular(32),
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        height: 56,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slotWidth = constraints.maxWidth / widget.items.length;

            return Stack(
              children: [
                AnimatedBuilder(
                  animation: _pillController,
                  builder: (context, _) {
                    final clampedPos = _pillController.value.clamp(
                      0.0,
                      (widget.items.length - 1).toDouble(),
                    );
                    return Positioned(
                      left: clampedPos * slotWidth,
                      top: 0,
                      bottom: 0,
                      width: slotWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(
                            alpha: isDark ? 0.22 : 0.14,
                          ),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: colors.accent.withValues(alpha: 0.32),
                            width: 1,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                Row(
                  children: [
                    for (var index = 0; index < widget.items.length; index++)
                      Expanded(
                        child: _NavSlot(
                          item: widget.items[index],
                          isSelected: index == activeIndex,
                          colors: colors,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            widget.onTap(index);
                          },
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.item,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  final GlassNavItem item;
  final bool isSelected;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = isSelected ? colors.accent : colors.textSecondary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? item.activeIcon : item.icon,
                size: 22,
                color: foreground,
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.label.copyWith(
                  color: foreground,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
