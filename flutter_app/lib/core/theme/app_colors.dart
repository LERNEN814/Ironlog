// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Semantic theme color tokens for IronLog's adaptive light and dark themes.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.canvas,
    required this.cardSurface,
    required this.cardBorder,
    required this.glassTint,
    required this.accent,
    required this.recoveryLow,
    required this.recoveryMid,
    required this.recoveryHigh,
    required this.textPrimary,
    required this.textSecondary,
  });

  final Color canvas;
  final Color cardSurface;
  final Color cardBorder;
  final Color glassTint;
  final Color accent;
  final Color recoveryLow;
  final Color recoveryMid;
  final Color recoveryHigh;
  final Color textPrimary;
  final Color textSecondary;

  static const AppColors light = AppColors(
    canvas: Color(0xFFF4F6FA),
    cardSurface: Color(0xD1FFFFFF),
    cardBorder: Color(0xE6FFFFFF),
    glassTint: Color(0xCCF4F6FA),
    accent: Color(0xFFF05A22),
    recoveryLow: Color(0xFF10B981),
    recoveryMid: Color(0xFFF59E0B),
    recoveryHigh: Color(0xFFEF4444),
    textPrimary: Color(0xFF111827),
    textSecondary: Color(0xFF4B5563),
  );

  static const AppColors dark = AppColors(
    canvas: Color(0xFF0B0E14),
    cardSurface: Color(0xCC161B26),
    cardBorder: Color(0x1AFFFFFF),
    glassTint: Color(0xB8161B26),
    accent: Color(0xFFFF8F4A),
    recoveryLow: Color(0xFF10B981),
    recoveryMid: Color(0xFFF59E0B),
    recoveryHigh: Color(0xFFEF4444),
    textPrimary: Color(0xFFF3F4F6),
    textSecondary: Color(0xFF9CA3AF),
  );

  /// Resolves [AppColors] from the nearest [Theme], falling back to the
  /// brightness-matching default palette when the extension is absent.
  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.light ? light : dark);
  }

  @override
  AppColors copyWith({
    Color? canvas,
    Color? cardSurface,
    Color? cardBorder,
    Color? glassTint,
    Color? accent,
    Color? recoveryLow,
    Color? recoveryMid,
    Color? recoveryHigh,
    Color? textPrimary,
    Color? textSecondary,
  }) {
    return AppColors(
      canvas: canvas ?? this.canvas,
      cardSurface: cardSurface ?? this.cardSurface,
      cardBorder: cardBorder ?? this.cardBorder,
      glassTint: glassTint ?? this.glassTint,
      accent: accent ?? this.accent,
      recoveryLow: recoveryLow ?? this.recoveryLow,
      recoveryMid: recoveryMid ?? this.recoveryMid,
      recoveryHigh: recoveryHigh ?? this.recoveryHigh,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      recoveryLow: Color.lerp(recoveryLow, other.recoveryLow, t)!,
      recoveryMid: Color.lerp(recoveryMid, other.recoveryMid, t)!,
      recoveryHigh: Color.lerp(recoveryHigh, other.recoveryHigh, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
    );
  }
}
