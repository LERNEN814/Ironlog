import 'dart:ui' as ui;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Optical typography tokens and tabular-number helpers for IronLog.
abstract final class AppTypography {
  static const TextStyle heroMetric = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    height: 1.12,
    letterSpacing: -0.8,
    fontFeatures: [ui.FontFeature.tabularFigures()],
  );

  static const TextStyle pageTitle = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.4,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    height: 1.25,
    letterSpacing: -0.2,
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: -0.1,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0.2,
  );

  static const TextStyle label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: 0.35,
  );

  /// Enforces `FontFeature.tabularFigures()` on [style] while preserving any
  /// existing font features.
  static TextStyle tabularNumbers(TextStyle style) {
    final existing = style.fontFeatures ?? const <ui.FontFeature>[];
    if (existing.contains(const ui.FontFeature.tabularFigures())) {
      return style;
    }
    return style.copyWith(
      fontFeatures: <ui.FontFeature>[
        ...existing,
        const ui.FontFeature.tabularFigures(),
      ],
    );
  }

  static TextTheme textTheme(AppColors colors) {
    return TextTheme(
      displaySmall: heroMetric.copyWith(color: colors.textPrimary),
      headlineSmall: pageTitle.copyWith(color: colors.textPrimary),
      titleLarge: sectionTitle.copyWith(color: colors.textPrimary),
      titleMedium: cardTitle.copyWith(color: colors.textPrimary),
      bodyLarge: body.copyWith(fontSize: 15, color: colors.textPrimary),
      bodyMedium: body.copyWith(color: colors.textPrimary),
      bodySmall: caption.copyWith(color: colors.textSecondary),
      labelLarge: bodyStrong.copyWith(color: colors.textPrimary),
      labelMedium: caption.copyWith(color: colors.textSecondary),
      labelSmall: label.copyWith(color: colors.textSecondary),
    );
  }
}
