import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_liquid_glasses/flutter_liquid_glasses.dart';

import '../../theme/app_colors.dart';

/// Material tier controlling whether a surface uses refractive Liquid Glass
/// shaders (`floating`) or lightweight translucent styling (`card`).
enum IronGlassTier { floating, card }

/// Unified layered glass container enforcing IronLog's performance and
/// accessibility rules.
///
/// Only [IronGlassTier.floating] mounts `flutter_liquid_glasses`'s
/// [GlassSurface] — and only when refraction is enabled, animations are not
/// disabled, and Impeller shader filters are supported. Scrolling cards
/// ([IronGlassTier.card]) and headless/non-Impeller hosts automatically use a
/// clean, crash-free fallback surface.
class IronGlassSurface extends StatelessWidget {
  const IronGlassSurface({
    super.key,
    required this.child,
    this.tier = IronGlassTier.card,
    this.borderRadius,
    this.padding,
    this.enableRefraction = true,
  });

  final Widget child;
  final IronGlassTier tier;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final bool enableRefraction;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final resolvedRadius =
        borderRadius ??
        BorderRadius.circular(tier == IronGlassTier.floating ? 28 : 24);
    final content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (tier == IronGlassTier.card) {
      return _buildCardSurface(
        colors: colors,
        isDark: isDark,
        radius: resolvedRadius,
        child: content,
      );
    }

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final useLiquidShader =
        enableRefraction &&
        !disableAnimations &&
        ui.ImageFilter.isShaderFilterSupported;

    if (useLiquidShader) {
      return _buildFloatingShaderSurface(
        colors: colors,
        isDark: isDark,
        radius: resolvedRadius,
        child: content,
      );
    }

    return _buildFloatingFallbackSurface(
      colors: colors,
      isDark: isDark,
      radius: resolvedRadius,
      disableAnimations: disableAnimations,
      child: content,
    );
  }

  Widget _buildCardSurface({
    required AppColors colors,
    required bool isDark,
    required BorderRadius radius,
    required Widget child,
  }) {
    final shadowColor = isDark
        ? Colors.black.withValues(alpha: 0.28)
        : const Color(0xFF0F172A).withValues(alpha: 0.06);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: isDark ? 16 : 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.cardSurface,
            borderRadius: radius,
            border: Border.all(color: colors.cardBorder, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildFloatingShaderSurface({
    required AppColors colors,
    required bool isDark,
    required BorderRadius radius,
    required Widget child,
  }) {
    final tint = colors.glassTint;
    final fallbackSurface = colors.cardSurface.withValues(alpha: 1.0);
    final glassTheme = GlassThemeData(
      navigationSurface: tint,
      topbarSurface: tint,
      menuSurface: tint,
      fallbackSurface: fallbackSurface,
    );
    final params = GlassParams(
      cornerRadius: radius.topLeft.x,
      refractionHeight: 14,
      refractionAmount: -24,
      depthEffect: 1,
      chromatic: 1.5,
      saturation: 1.35,
      surfaceColor: <double>[tint.r, tint.g, tint.b, tint.a],
      highlightColor: isDark
          ? const <double>[1, 1, 1]
          : const <double>[1, 1, 1],
      highlightAlpha: isDark ? 0.22 : 0.65,
      highlightStroke: 1.0,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: GlassTheme(
          data: glassTheme,
          child: GlassSurface(
            blurSigma: 10,
            params: params,
            fallbackColor: fallbackSurface,
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingFallbackSurface({
    required AppColors colors,
    required bool isDark,
    required BorderRadius radius,
    required bool disableAnimations,
    required Widget child,
  }) {
    final surfaceColor = disableAnimations
        ? colors.glassTint.withValues(alpha: 0.92)
        : colors.glassTint;
    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: radius,
        border: Border.all(color: colors.cardBorder, width: 1),
      ),
      child: child,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.1),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: disableAnimations
            ? decorated
            : BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: decorated,
              ),
      ),
    );
  }
}
