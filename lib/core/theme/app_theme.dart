import 'package:flutter/material.dart';

abstract final class AppColors {
  static const orange = Color(0xFFF46F20);
  static const orangeSoft = Color(0xFFFFF1E8);
  static const orangeBorder = Color(0xFFFFD2B8);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF5F6368);
  static const canvas = Color(0xFFF4F4F5);
  static const line = Color(0xFFE4E4E7);
  static const success = Color(0xFF16803B);
  static const successSoft = Color(0xFFE9F7EE);
  static const error = Color(0xFFB42318);
  static const errorSoft = Color(0xFFFFF0EF);
}

abstract final class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.orange,
      primary: AppColors.orange,
      surface: Colors.white,
      error: AppColors.error,
    ),
    scaffoldBackgroundColor: Colors.white,
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        fontSize: 28,
        height: 1.18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: AppColors.ink,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.orange),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
  );
}
