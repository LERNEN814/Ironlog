import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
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

/// Floating Liquid Glass capsule navigation bar featuring GymMane-style
/// asymmetric stretch-and-squash pill motion, horizontal drag scrubbing, and
/// press/selection spring scale + icon cross-fade.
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

class _GlassNavBarState extends State<GlassNavBar> {
  double? _dragX;
  int? _hover;
  int? _pressed;
  double _totalWidth = 0;

  int get _clampedIndex {
    if (widget.items.isEmpty) return 0;
    return widget.currentIndex.clamp(0, widget.items.length - 1);
  }

  int get _displayIndex => _hover ?? _clampedIndex;

  double _slotLeft(int index, double slotWidth) => index * slotWidth;

  int _nearestIndex(double dx, double slotWidth) {
    if (slotWidth <= 0) return 0;
    return (dx / slotWidth).floor().clamp(0, widget.items.length - 1);
  }

  void _dragTo(double dx, double slotWidth) {
    if (widget.items.isEmpty) return;
    final near = _nearestIndex(dx, slotWidth);
    if (near != _hover) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _dragX = dx.clamp(slotWidth / 2, _totalWidth - slotWidth / 2);
      _hover = near;
    });
  }

  void _dragEnd() {
    final target = _hover;
    setState(() {
      _dragX = null;
      _hover = null;
    });
    if (target != null && target != _clampedIndex) {
      widget.onTap(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeIndex = _displayIndex;

    return IronGlassSurface(
      tier: IronGlassTier.floating,
      borderRadius: BorderRadius.circular(32),
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        height: 56,
        child: LayoutBuilder(
          builder: (context, constraints) {
            _totalWidth = constraints.maxWidth;
            final slotWidth = constraints.maxWidth / widget.items.length;
            final drag = _dragX;
            final pillColor = colors.accent.withValues(
              alpha: isDark ? 0.22 : 0.14,
            );

            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (details) {
                HapticFeedback.selectionClick();
                _dragTo(details.localPosition.dx, slotWidth);
              },
              onHorizontalDragUpdate: (details) {
                if (_dragX != null) {
                  _dragTo(details.localPosition.dx, slotWidth);
                }
              },
              onHorizontalDragEnd: (_) {
                if (_dragX != null) _dragEnd();
              },
              onHorizontalDragCancel: () {
                if (_dragX != null) _dragEnd();
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _LiquidNavPill(
                    left: _slotLeft(activeIndex, slotWidth),
                    dragLeft: drag == null ? null : drag - slotWidth / 2,
                    width: slotWidth,
                    color: pillColor,
                    borderColor: colors.accent.withValues(alpha: 0.34),
                  ),
                  Row(
                    children: [
                      for (var index = 0; index < widget.items.length; index++)
                        Expanded(
                          child: _NavSlot(
                            item: widget.items[index],
                            isSelected: index == activeIndex,
                            isLifted: index == activeIndex && drag != null,
                            isPressed: _pressed == index && drag == null,
                            colors: colors,
                            onPressChanged: (pressed) {
                              setState(() => _pressed = pressed ? index : null);
                            },
                            onLongPressStart: (details) {
                              HapticFeedback.mediumImpact();
                              _dragTo(
                                _slotLeft(index, slotWidth) +
                                    details.localPosition.dx,
                                slotWidth,
                              );
                            },
                            onLongPressMoveUpdate: (details) {
                              _dragTo(
                                _slotLeft(index, slotWidth) +
                                    details.localPosition.dx,
                                slotWidth,
                              );
                            },
                            onLongPressEnd: _dragEnd,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              widget.onTap(index);
                            },
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LiquidNavPill extends StatefulWidget {
  const _LiquidNavPill({
    required this.left,
    required this.width,
    required this.color,
    required this.borderColor,
    this.dragLeft,
  });

  final double left;
  final double? dragLeft;
  final double width;
  final Color color;
  final Color borderColor;

  @override
  State<_LiquidNavPill> createState() => _LiquidNavPillState();
}

class _LiquidNavPillState extends State<_LiquidNavPill>
    with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  late final AnimationController _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    reverseDuration: const Duration(milliseconds: 340),
  );

  late double _from = widget.left;
  late double _shown = widget.left;

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
  static const Cubic _liftCurve = Cubic(0.3, 1.25, 0.5, 1);
  static const Cubic _leadCurve = Cubic(0.2, 1.35, 0.35, 1);
  static const Cubic _trailCurve = Cubic(0.45, 0, 0.2, 1);

  @override
  void didUpdateWidget(_LiquidNavPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dragging = widget.dragLeft != null;
    if (dragging != (oldWidget.dragLeft != null)) {
      if (disableAnimations) {
        _lift.value = dragging ? 1 : 0;
      } else {
        dragging ? _lift.forward() : _lift.reverse();
      }
    }
    if (dragging) return;
    if (oldWidget.left == widget.left && oldWidget.dragLeft == null) return;
    _from = _shown;
    if (disableAnimations) {
      _move.value = 1;
      _shown = widget.left;
    } else {
      _move.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_move, _lift]),
      builder: (context, _) {
        final lift = _liftCurve.transform(_lift.value.clamp(0.0, 1.0));
        final double l;
        final double r;
        var squash = 1.0;
        final drag = widget.dragLeft;
        if (drag != null) {
          l = drag;
          r = drag + widget.width;
        } else {
          final t = _move.value;
          final to = widget.left;
          final right = to >= _from;
          final lead = _leadCurve.transform(t);
          final trail = _trailCurve.transform(t);
          l = _lerp(_from, to, right ? trail : lead);
          r = _lerp(_from + widget.width, to + widget.width, right ? lead : trail);
          squash =
              1 - 0.12 * (1 - (2 * t - 1).abs()) * (to == _from ? 0.0 : 1.0);
        }
        _shown = l;
        final grow = 4.0 * lift;
        final inset = 4.0 * (1 - squash);

        return Positioned(
          left: l - grow,
          width: math.max(0.0, r - l + 2 * grow),
          top: inset,
          bottom: inset,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.lerp(
                widget.color,
                widget.color.withValues(
                  alpha: (widget.color.a * 1.45).clamp(0.0, 1.0),
                ),
                lift,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: widget.borderColor,
                width: 1,
              ),
              boxShadow: lift <= 0.01
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18 * lift),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
          ),
        );
      },
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.item,
    required this.isSelected,
    required this.isLifted,
    required this.isPressed,
    required this.colors,
    required this.onPressChanged,
    required this.onLongPressStart,
    required this.onLongPressMoveUpdate,
    required this.onLongPressEnd,
    required this.onTap,
  });

  final GlassNavItem item;
  final bool isSelected;
  final bool isLifted;
  final bool isPressed;
  final AppColors colors;
  final ValueChanged<bool> onPressChanged;
  final GestureLongPressStartCallback onLongPressStart;
  final GestureLongPressMoveUpdateCallback onLongPressMoveUpdate;
  final VoidCallback onLongPressEnd;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = isSelected ? colors.accent : colors.textSecondary;
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      button: true,
      selected: isSelected,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onTapDown: (_) => onPressChanged(true),
        onTapUp: (_) => onPressChanged(false),
        onTapCancel: () => onPressChanged(false),
        onLongPressStart: onLongPressStart,
        onLongPressMoveUpdate: onLongPressMoveUpdate,
        onLongPressEnd: (_) => onLongPressEnd(),
        onLongPressCancel: onLongPressEnd,
        child: AnimatedScale(
          scale: disableAnimations
              ? 1.0
              : (isPressed ? 0.88 : (isLifted ? 1.07 : 1.0)),
          duration: disableAnimations
              ? Duration.zero
              : Duration(milliseconds: isPressed ? 100 : 320),
          curve: isPressed ? Curves.easeOut : Curves.easeOutBack,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: isSelected ? 1.0 : 0.0),
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  builder: (context, v, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      Opacity(
                        opacity: (1 - v).clamp(0.0, 1.0),
                        child: Icon(
                          item.icon,
                          size: 22,
                          color: colors.textSecondary,
                        ),
                      ),
                      Opacity(
                        opacity: v.clamp(0.0, 1.0),
                        child: Icon(
                          item.activeIcon,
                          size: 22,
                          color: colors.accent,
                        ),
                      ),
                    ],
                  ),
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
      ),
    );
  }
}
