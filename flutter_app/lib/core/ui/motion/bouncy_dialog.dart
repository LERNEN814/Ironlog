import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'iron_springs.dart';

/// Presents a modal dialog with Neon Motion UI's spring pop-in (`0.90 -> 1.0`,
/// `stiffness 190 / dampingRatio 0.42`) and a single static modal backdrop blur
/// (strictly guarded by `MediaQuery.disableAnimations` so scrolling lists never
/// carry per-card blur cost).
Future<T?> showIronBouncyDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  String barrierLabel = '关闭对话框',
}) {
  final disableMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: Colors.transparent,
    transitionDuration: disableMotion
        ? IronSprings.reducedMotionDuration
        : const Duration(milliseconds: 340),
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
    transitionBuilder: (dialogContext, animation, _, child) {
      if (disableMotion) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: Colors.black.withValues(alpha: 0.50)),
            FadeTransition(opacity: animation, child: child),
          ],
        );
      }
      final fade = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: fade,
            builder: (_, _) {
              final sigma = 14.0 * fade.value;
              return BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: ColoredBox(
                  color: Colors.black.withValues(alpha: 0.46 * fade.value),
                ),
              );
            },
          ),
          _BouncyScaleEntrance(
            animation: animation,
            child: child,
          ),
        ],
      );
    },
  );
}

class _BouncyScaleEntrance extends StatefulWidget {
  const _BouncyScaleEntrance({
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  State<_BouncyScaleEntrance> createState() => _BouncyScaleEntranceState();
}

class _BouncyScaleEntranceState extends State<_BouncyScaleEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleController;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController.unbounded(value: 0.90, vsync: this);
    _scaleController.animateWith(
      SpringSimulation(IronSprings.dialogEnter, 0.90, 1.0, 0.0),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(
      parent: widget.animation,
      curve: Curves.easeOutCubic,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([fade, _scaleController]),
      builder: (_, child) {
        final isReversing =
            widget.animation.status == AnimationStatus.reverse;
        final scale = isReversing
            ? 0.92 + 0.08 * fade.value
            : _scaleController.value;
        return Opacity(
          opacity: fade.value.clamp(0.0, 1.0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: widget.child,
    );
  }
}
