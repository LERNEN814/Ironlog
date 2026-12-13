// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'iron_springs.dart';

/// Interactive press container with instant pointer-down compression and
/// under-damped spring rebound on release.
///
/// Automatically disables scale motion when `MediaQuery.disableAnimations` is
/// active while preserving tap and long-press callbacks.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.96,
    this.enabled = true,
    this.haptic = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enabled;
  final bool haptic;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(value: 1.0, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_disableAnimations && _controller.value != 1.0) {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant PressableScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isInteractive =
        widget.enabled && (widget.onTap != null || widget.onLongPress != null);
    if (!isInteractive) {
      _springToRest();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pressDown() {
    if (!widget.enabled || _disableAnimations) return;
    _controller.animateTo(
      widget.pressedScale,
      duration: const Duration(milliseconds: 70),
      curve: Curves.easeOutCubic,
    );
  }

  void _springToRest() {
    if (_disableAnimations) {
      _controller.value = 1.0;
      return;
    }
    if ((_controller.value - 1.0).abs() < 1e-4) {
      _controller.value = 1.0;
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        IronSprings.interactive,
        _controller.value,
        1.0,
        0.0,
      ),
    );
  }

  void _handleTap() {
    if (!widget.enabled) return;
    if (widget.haptic) {
      HapticFeedback.selectionClick();
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final hasCallbacks =
        widget.enabled && (widget.onTap != null || widget.onLongPress != null);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: hasCallbacks ? (_) => _pressDown() : null,
      onPointerUp: hasCallbacks ? (_) => _springToRest() : null,
      onPointerCancel: hasCallbacks ? (_) => _springToRest() : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled && widget.onTap != null ? _handleTap : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        onTapCancel: hasCallbacks ? _springToRest : null,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final scale = _disableAnimations ? 1.0 : _controller.value;
            return Transform.scale(scale: scale, child: child);
          },
          child: widget.child,
        ),
      ),
    );
  }
}
