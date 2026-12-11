import 'package:flutter/material.dart';

/// Universidad de Lima palette: institutional orange and neutral greys.
/// Green is reserved for the delivery-service connection badge.
abstract final class AppColors {
  static const orange = Color(0xFFFF511E);

  /// Darker shade of [orange] for small text on [orangeSoft].
  static const orangeDark = Color(0xFFB8360D);
  static const orangeSoft = Color(0xFFF4E3DB);
  static const orangeBorder = Color(0xFFF2B9A3);
  static const ink = Color(0xFF2E2E2E);
  static const graphite = Color(0xFF3A3A3A);
  static const muted = Color(0xFF616161);
  static const subtle = Color(0xFF888888);
  static const canvas = Color(0xFFF5F5F5);
  static const line = Color(0xFFDDDDDD);

  /// Only for the delivery-service connection («Servicio principal»).
  static const success = Color(0xFF16803B);
  static const successSoft = Color(0xFFE9F7EE);
  static const error = Color(0xFFB42318);
  static const errorSoft = Color(0xFFFFF0EF);
}

abstract final class AppTheme {
  static final _scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.orange,
        // Grey surfaces: no orange tint on cards, sheets or dialogs.
        dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
      ).copyWith(
        primary: AppColors.orange,
        onPrimary: Colors.white,
        primaryContainer: AppColors.orangeSoft,
        onPrimaryContainer: AppColors.orangeDark,
        secondary: AppColors.muted,
        secondaryContainer: AppColors.orangeSoft,
        onSecondaryContainer: AppColors.orangeDark,
        surface: Colors.white,
        onSurface: AppColors.ink,
        onSurfaceVariant: AppColors.muted,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: Colors.white,
        surfaceContainer: AppColors.canvas,
        surfaceContainerHigh: AppColors.canvas,
        surfaceContainerHighest: const Color(0xFFEEEEEE),
        outline: AppColors.subtle,
        outlineVariant: AppColors.line,
        error: AppColors.error,
      );

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: _scheme,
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
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.graphite,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppColors.muted,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.subtle,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.subtle,
        ),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line),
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
