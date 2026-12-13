// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Color tokens used by GymMane-derived heatmap and calendar widgets, resolved
/// directly from IronLog's active [AppColors] and brightness.
@immutable
class HeatmapKitColors {
  const HeatmapKitColors({
    required this.bg,
    required this.bgRaised,
    required this.bgRaised2,
    required this.border,
    required this.text,
    required this.textSecondary,
    required this.textTertiary,
    required this.ember,
    required this.accent,
    required this.sage,
    required this.warn,
    required this.danger,
    required this.heatEmpty,
  });

  final Color bg;
  final Color bgRaised;
  final Color bgRaised2;
  final Color border;
  final Color text;
  final Color textSecondary;
  final Color textTertiary;
  final Color ember;
  final Color accent;
  final Color sage;
  final Color warn;
  final Color danger;
  final Color heatEmpty;

  static HeatmapKitColors of(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final isDark = theme.brightness == Brightness.dark;
    if (isDark) {
      return HeatmapKitColors(
        bg: colors.canvas,
        bgRaised: const Color(0xFF161B26),
        bgRaised2: const Color(0xFF283142),
        border: const Color(0xFF3A4458),
        text: colors.textPrimary,
        textSecondary: colors.textSecondary,
        textTertiary: const Color(0xFF6B7280),
        ember: colors.accent,
        accent: colors.accent,
        sage: colors.recoveryLow,
        warn: colors.recoveryMid,
        danger: colors.recoveryHigh,
        heatEmpty: const Color(0xFF1F2633),
      );
    }
    return HeatmapKitColors(
      bg: colors.canvas,
      bgRaised: const Color(0xFFFFFFFF),
      bgRaised2: const Color(0xFFE2E7F0),
      border: const Color(0xFFD0D8E6),
      text: colors.textPrimary,
      textSecondary: colors.textSecondary,
      textTertiary: const Color(0xFF7B8496),
      ember: colors.accent,
      accent: colors.accent,
      sage: colors.recoveryLow,
      warn: colors.recoveryMid,
      danger: colors.recoveryHigh,
      heatEmpty: const Color(0xFFE4E9F2),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HeatmapKitColors &&
      other.bg == bg &&
      other.bgRaised == bgRaised &&
      other.bgRaised2 == bgRaised2 &&
      other.border == border &&
      other.text == text &&
      other.textSecondary == textSecondary &&
      other.textTertiary == textTertiary &&
      other.ember == ember &&
      other.accent == accent &&
      other.sage == sage &&
      other.warn == warn &&
      other.danger == danger &&
      other.heatEmpty == heatEmpty;

  @override
  int get hashCode => Object.hash(
    bg,
    bgRaised,
    bgRaised2,
    border,
    text,
    textSecondary,
    textTertiary,
    ember,
    accent,
    sage,
    warn,
    danger,
    heatEmpty,
  );
}
