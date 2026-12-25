// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../theme/app_colors.dart';
import 'iron_haptics.dart';
import 'iron_springs.dart';

/// Single-driver asymmetric spring press shell inspired by Neon Motion UI.
///
/// One [AnimationController] drives `pressProgress` in `[0.0, 1.0]`:
/// - Pointer down: crisp, zero-wobble [IronSprings.pressDown] (`1500 / 0.92`)
/// - Pointer up: playful, single-settle [IronSprings.pressUp] (`440 / 0.46`)
///
/// Optionally drives a pressed accent outline glow and subtle surface wash from
/// the exact same progress value without rebuilding [child].
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.enabled = true,
    this.haptic = false,
    this.heavyHaptic = false,
    this.accentGlow = false,
    this.glowBorderRadius,
    this.glowColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enabled;
  final bool haptic;
  final bool heavyHaptic;
  final bool accentGlow;
  final BorderRadius? glowBorderRadius;
  final Color? glowColor;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressController;
  bool _disableAnimations = false;
  DateTime? _pressStartedAt;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController.unbounded(value: 0.0, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations && _pressController.value != 0.0) {
      _pressController.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant PressableScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isInteractive =
        widget.enabled && (widget.onTap != null || widget.onLongPress != null);
    if (!isInteractive) {
      _releaseToRest(playReleaseHaptic: false);
    }
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _pressDown() {
    if (!widget.enabled) return;
    _pressStartedAt = DateTime.now();
    if (widget.haptic) {
      if (widget.heavyHaptic) {
        IronHaptics.heavyPressStart();
      } else {
        IronHaptics.pressStart();
      }
    }
    if (_disableAnimations) return;
    _pressController.animateWith(
      SpringSimulation(
        IronSprings.pressDown,
        _pressController.value,
        1.0,
        0.0,
      ),
    );
  }

  void _releaseToRest({required bool playReleaseHaptic}) {
    final heldMs = _pressStartedAt == null
        ? 0
        : DateTime.now().difference(_pressStartedAt!).inMilliseconds;
    _pressStartedAt = null;
    if (playReleaseHaptic && widget.haptic && heldMs >= 140) {
      IronHaptics.releaseAfterPress();
    }
    if (_disableAnimations) {
      _pressController.value = 0.0;
      return;
    }
    if (_pressController.value.abs() < 1e-4) {
      _pressController.value = 0.0;
      return;
    }
    _pressController.animateWith(
      SpringSimulation(
        IronSprings.pressUp,
        _pressController.value,
        0.0,
        0.0,
      ),
    );
  }

  void _handleTap() {
    if (!widget.enabled) return;
    if (widget.haptic) {
      IronHaptics.lightClick();
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final hasCallbacks =
        widget.enabled && (widget.onTap != null || widget.onLongPress != null);
    final accent = widget.glowColor ?? AppColors.of(context).accent;
    final radius = widget.glowBorderRadius ?? BorderRadius.circular(24);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: hasCallbacks ? (_) => _pressDown() : null,
      onPointerUp: hasCallbacks
          ? (_) => _releaseToRest(playReleaseHaptic: true)
          : null,
      onPointerCancel: hasCallbacks
          ? (_) => _releaseToRest(playReleaseHaptic: false)
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled && widget.onTap != null ? _handleTap : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        onTapCancel: hasCallbacks
            ? () => _releaseToRest(playReleaseHaptic: false)
            : null,
        child: AnimatedBuilder(
          animation: _pressController,
          builder: (context, child) {
            if (_disableAnimations) return child!;
            final p = _pressController.value;
            final clampedP = p.clamp(0.0, 1.0);
            final scale = 1.0 - p * (1.0 - widget.pressedScale);

            Widget content = child!;
            if (widget.accentGlow && clampedP > 0.01) {
              content = DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: accent.withValues(alpha: clampedP * 0.07),
                  border: Border.all(
                    color: accent.withValues(alpha: clampedP * 0.85),
                    width: 0.75 + clampedP * 0.9,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: clampedP * 0.34),
                        blurRadius: 10 * clampedP,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: content,
                ),
              );
            }

            return Transform.scale(scale: scale, child: content);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
