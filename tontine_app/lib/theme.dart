// Thème « vert et or » : couleurs définies à la main (pas de génération
// automatique, qui ternit les teintes).

import 'package:flutter/material.dart';

class AppColors {
  static const green = Color(0xFF0B6E4F);
  static const greenDark = Color(0xFF07513A);
  static const greenLight = Color(0xFFD5EFE4);
  static const gold = Color(0xFFF2B705);
  static const goldLight = Color(0xFFFFF3C4);
  static const background = Color(0xFFF7F9F8);
  static const red = Color(0xFFD64545);
  static const text = Color(0xFF17231E);
  static const textMuted = Color(0xFF5E6B65);
  static const border = Color(0xFFE1E8E4);
}

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.green,
    onPrimary: Colors.white,
    primaryContainer: AppColors.greenLight,
    onPrimaryContainer: AppColors.greenDark,
    secondary: AppColors.gold,
    onSecondary: AppColors.text,
    secondaryContainer: AppColors.goldLight,
    onSecondaryContainer: Color(0xFF5C4500),
    tertiary: AppColors.greenDark,
    onTertiary: Colors.white,
    error: AppColors.red,
    onError: Colors.white,
    surface: Colors.white,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textMuted,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: AppColors.background,
    surfaceContainer: AppColors.background,
    surfaceContainerHigh: Color(0xFFEEF3F0),
    surfaceContainerHighest: Color(0xFFE6EDE9),
    outline: Color(0xFFB9C6BF),
    outlineVariant: AppColors.border,
  );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.green,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.greenLight,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? AppColors.green
              : AppColors.textMuted)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w400,
          color: s.contains(WidgetState.selected)
              ? AppColors.green
              : AppColors.textMuted)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.green,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: AppColors.green),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.gold,
      foregroundColor: AppColors.text,
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: AppColors.greenLight,
      checkmarkColor: AppColors.green,
      side: const BorderSide(color: AppColors.border),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.green, width: 2),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.greenDark,
      contentTextStyle: TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
    popupMenuTheme: const PopupMenuThemeData(color: Colors.white),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
  );
}
