import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: AppColors.background,
      visualDensity: VisualDensity.compact,

      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.primary,
        surface: AppColors.card,
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),

      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 1,
        margin: const EdgeInsets.only(bottom: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        titleTextStyle: const TextStyle(
          color: AppColors.textDark,
          fontSize: 15.0,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: const TextStyle(
          color: AppColors.textDark,
          fontSize: 13.0,
        ),
      ),

      dataTableTheme: DataTableThemeData(
        dataRowMinHeight: 32,
        dataRowMaxHeight: 38,
        headingRowHeight: 34,
        horizontalMargin: 10,
        columnSpacing: 16,
        headingTextStyle: const TextStyle(
          color: AppColors.textLight,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        dataTextStyle: const TextStyle(
          color: AppColors.textDark,
          fontSize: 12.0,
          fontWeight: FontWeight.w400,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(0, 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        fillColor: const Color(0xFFF8F9FC),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),

      dividerColor: AppColors.border,

      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: AppColors.textDark, fontSize: 13.5, fontWeight: FontWeight.w500, height: 1.3),
        bodyMedium: TextStyle(color: AppColors.textDark, fontSize: 12.0, fontWeight: FontWeight.w400, height: 1.3),
        bodySmall: TextStyle(color: AppColors.textLight, fontSize: 11.5, fontWeight: FontWeight.w400, height: 1.2),
        headlineMedium: TextStyle(color: AppColors.textDark, fontSize: 18.0, fontWeight: FontWeight.bold),
        headlineSmall: TextStyle(color: AppColors.textDark, fontSize: 17.0, fontWeight: FontWeight.bold),
        titleLarge: TextStyle(color: AppColors.textDark, fontSize: 15.0, fontWeight: FontWeight.bold),
        titleMedium: TextStyle(color: AppColors.textDark, fontSize: 13.5, fontWeight: FontWeight.w600),
        titleSmall: TextStyle(color: AppColors.textDark, fontSize: 12.5, fontWeight: FontWeight.w600),
        labelLarge: TextStyle(color: AppColors.textLight, fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}
