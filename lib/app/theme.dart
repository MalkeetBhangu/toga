import 'package:flutter/material.dart';

ThemeData buildTogaTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0D3D8E),
    primary: const Color(0xFF0D3D8E),
    primaryContainer: const Color(0xFFD9E0FA),
    onPrimaryContainer: const Color(0xFF071F52),
    secondary: const Color(0xFF00695C),
    surface: const Color(0xFFF5F6FA),
    onSurface: const Color(0xFF181B23),
    onSurfaceVariant: const Color(0xFF414658),
    outline: const Color(0xFFA1A6B4),
    outlineVariant: const Color(0xFFBFC3D0),
    surfaceContainerLowest: const Color(0xFFFFFFFF),
    surfaceContainerHigh: const Color(0xFFEBEBF3),
    surfaceContainerHighest: const Color(0xFFE6E6EF),
  );
  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: colors.outlineVariant),
  );
  final theme = ThemeData(colorScheme: colors);
  final buttonText = theme.textTheme.labelLarge?.copyWith(
    fontWeight: FontWeight.w600,
  );

  return theme.copyWith(
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      constraints: const BoxConstraints(minHeight: 52),
      hintStyle: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
      border: fieldBorder,
      enabledBorder: fieldBorder,
      focusedBorder: fieldBorder.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: colors.surfaceContainerLowest,
        foregroundColor: colors.secondary,
        side: BorderSide(color: colors.outlineVariant),
        textStyle: buttonText,
      ),
    ),
  );
}
