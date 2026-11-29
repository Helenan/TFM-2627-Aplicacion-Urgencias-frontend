import 'package:flutter/material.dart';

import 'colors.dart';
import 'read_only_field_theme.dart';

class AppTheme {
  static ThemeData mainTheme = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      error: AppColors.error,
      errorContainer: AppColors.errorBackground,
    ),
    scaffoldBackgroundColor: AppColors.mainBackground,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.componentBackground,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 18,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.borderColor,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.borderColor,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: AppColors.primary,
          width: 1.5,
        ),
      ),
    ),
    extensions: [
      ReadOnlyFieldTheme(
        fillColor: AppColors.disabledBackground,
        textColor: AppColors.textColorDisabled,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.borderColor),
        ),
      ),
    ],
    elevatedButtonTheme:ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.componentBackground,
        minimumSize: const Size(double.infinity, 54),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.navBarBackground,
      // Read by NavEntry to style the label under each icon
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w500,
            color: AppColors.textColorDisabled,
          );
        }

        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: AppColors.textColorSelected,
          );
        }

        return const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: AppColors.textColor,
        );
      }),
    ),
  );
}