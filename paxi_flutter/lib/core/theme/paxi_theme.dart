import 'package:flutter/material.dart';

abstract final class PaxiColors {
  static const background = Color(0xFF0B0B0F);
  static const elevated = Color(0xFF111116);
  static const card = Color(0xFF18181C);
  static const cardAlt = Color(0xFF1E1E23);
  static const border = Color(0xFF2A2A2E);
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFA0A0A8);
  static const textTertiary = Color(0xFF6B6B72);
  static const gold = Color(0xFFD4AF37);
  static const goldOnDark = Color(0xFFE8C158);
  static const success = Color(0xFF3FBF5F);
  static const warning = Color(0xFFE8912D);
  static const error = Color(0xFFE24C4C);
}

abstract final class PaxiTheme {
  static ThemeData get dark {
    const colorScheme = ColorScheme.dark(
      primary: PaxiColors.gold,
      onPrimary: Color(0xFF15120A),
      secondary: PaxiColors.goldOnDark,
      surface: PaxiColors.card,
      onSurface: PaxiColors.textPrimary,
      error: PaxiColors.error,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: PaxiColors.background,
      canvasColor: PaxiColors.background,
      dividerColor: PaxiColors.border,
      appBarTheme: const AppBarTheme(
        backgroundColor: PaxiColors.background,
        foregroundColor: PaxiColors.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: PaxiColors.textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 30,
          height: 1.12,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        headlineMedium: TextStyle(
          fontSize: 25,
          height: 1.2,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          fontSize: 19,
          height: 1.25,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(fontSize: 15, height: 1.45),
        bodyMedium: TextStyle(fontSize: 13, height: 1.45),
        labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: PaxiColors.gold,
          foregroundColor: const Color(0xFF15120A),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: PaxiColors.textPrimary,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: PaxiColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: PaxiColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: PaxiColors.border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: PaxiColors.elevated,
        indicatorColor: PaxiColors.gold.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? PaxiColors.goldOnDark
                : PaxiColors.textSecondary,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: PaxiColors.card,
        hintStyle: const TextStyle(color: PaxiColors.textTertiary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: PaxiColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: PaxiColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: PaxiColors.gold, width: 1.4),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: PaxiColors.cardAlt,
      ),
    );
  }
}
