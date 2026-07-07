import 'package:flutter/material.dart';

/// Palette inspired by the neon night-city drift artwork.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFF070B16);
  static const Color panel = Color(0xFF0E1730);
  static const Color panelBorder = Color(0xFF1E2E52);
  static const Color accent = Color(0xFF2E7BFF);
  static const Color accentGlow = Color(0xFF5AA0FF);
  static const Color danger = Color(0xFFFF3B47);
  static const Color gold = Color(0xFFFFB627);
  static const Color textPrimary = Color(0xFFF2F6FF);
  static const Color textMuted = Color(0xFF9FB0D0);
}

class AppText {
  AppText._();

  static const String family = 'RobotoCondensed';

  static TextStyle title(double size, {Color color = AppColors.textPrimary}) {
    return TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      color: color,
      letterSpacing: 2.0,
      height: 1.05,
    );
  }

  static TextStyle label(double size, {Color color = AppColors.textPrimary}) {
    return TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
      letterSpacing: 1.0,
    );
  }
}

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.accent,
      secondary: AppColors.accentGlow,
      surface: AppColors.panel,
    ),
    fontFamily: 'Roboto',
  );
}
