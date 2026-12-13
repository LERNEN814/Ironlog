// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

class AppTheme {
  const AppTheme._();

  static ThemeMode resolveThemeMode(String mode) {
    return switch (mode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static ThemeData light() => _build(
    brightness: Brightness.light,
    colors: AppColors.light,
    surface: const Color(0xFFFFFFFF),
  );

  static ThemeData dark() => _build(
    brightness: Brightness.dark,
    colors: AppColors.dark,
    surface: const Color(0xFF161B26),
  );

  static ThemeData _build({
    required Brightness brightness,
    required AppColors colors,
    required Color surface,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: brightness,
      primary: colors.accent,
      surface: surface,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.canvas,
      textTheme: AppTypography.textTheme(colors),
      extensions: <ThemeExtension<dynamic>>[colors],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.canvas,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: colors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.cardBorder, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.canvas,
        indicatorColor: colors.accent.withValues(alpha: 0.16),
        labelTextStyle: WidgetStatePropertyAll(
          AppTypography.caption.copyWith(color: colors.textSecondary),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.textSecondary.withValues(alpha: 0.14),
        thickness: 1,
        space: 1,
      ),
    );
  }
}
