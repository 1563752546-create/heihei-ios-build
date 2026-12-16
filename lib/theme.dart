import 'package:flutter/material.dart';

class AppTheme {
  static const background = Color(0xFF0C0D10);
  static const surface = Color(0xFF17191F);
  static const surfaceHigh = Color(0xFF20232B);
  static const accent = Color(0xFFFF4D5E);
  static const accentSoft = Color(0x33FF4D5E);
  static const textPrimary = Color(0xFFF5F6F8);
  static const textSecondary = Color(0xFF969AA6);

  static ThemeData dark() {
    final scheme = const ColorScheme.dark(
      surface: background,
      primary: accent,
      secondary: accent,
      onSurface: textPrimary,
      onPrimary: Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: TextStyle(
            color: textPrimary, fontSize: 20, fontWeight: FontWeight.w700),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      dividerColor: Colors.white10,
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceHigh,
        contentTextStyle: TextStyle(color: textPrimary),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accent),
      ),
    );
  }
}
