// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../motion/pressable_scale.dart';
import 'iron_glass_surface.dart';

/// Scrolling-safe translucent content card built on [IronGlassTier.card].
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final resolvedRadius = borderRadius ?? BorderRadius.circular(24);
    final card = IronGlassSurface(
      tier: IronGlassTier.card,
      borderRadius: resolvedRadius,
      padding: padding,
      child: child,
    );

    if (onTap == null) {
      return card;
    }

    return PressableScale(
      onTap: onTap,
      pressedScale: 0.97,
      accentGlow: true,
      glowBorderRadius: resolvedRadius,
      child: card,
    );
  }
}
