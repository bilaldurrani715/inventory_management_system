import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/theme/app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => lightThemeForLocale(null);

  static ThemeData lightThemeForLocale(Locale? locale) {
    final bool isUrdu = locale?.languageCode == 'ur';
    final String primaryFont = isUrdu ? 'NotoNastaliqUrdu' : 'Inter';
    final List<String> fontFallbacks = isUrdu
        ? const ['NotoNastaliqUrdu', 'Noto_Nastaliq_Urdu', 'Roboto']
        : const ['Inter', 'NotoNastaliqUrdu', 'Roboto'];

    final double textHeight = isUrdu ? 1.65 : 1.3;

    return ThemeData(
      useMaterial3: true,
      fontFamily: primaryFont,
      fontFamilyFallback: fontFallbacks,
      scaffoldBackgroundColor: AppColors.background,
      visualDensity: VisualDensity.compact,

      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.primary,
        surface: AppColors.card,
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: primaryFont,
          fontFamilyFallback: fontFallbacks,
          color: Colors.white,
          fontSize: 18.0,
          fontWeight: FontWeight.bold,
          height: textHeight,
        ),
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
        titleTextStyle: TextStyle(
          fontFamily: primaryFont,
          fontFamilyFallback: fontFallbacks,
          color: AppColors.textDark,
          fontSize: 15.0,
          fontWeight: FontWeight.bold,
          height: textHeight,
        ),
        contentTextStyle: TextStyle(
          fontFamily: primaryFont,
          fontFamilyFallback: fontFallbacks,
          color: AppColors.textDark,
          fontSize: 13.0,
          height: textHeight,
        ),
      ),

      dataTableTheme: DataTableThemeData(
        dataRowMinHeight: isUrdu ? 38 : 32,
        dataRowMaxHeight: isUrdu ? 48 : 38,
        headingRowHeight: isUrdu ? 40 : 34,
        horizontalMargin: 10,
        columnSpacing: 16,
        headingTextStyle: TextStyle(
          fontFamily: primaryFont,
          fontFamilyFallback: fontFallbacks,
          color: AppColors.textLight,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          height: textHeight,
        ),
        dataTextStyle: TextStyle(
          fontFamily: primaryFont,
          fontFamilyFallback: fontFallbacks,
          color: AppColors.textDark,
          fontSize: 12.0,
          fontWeight: FontWeight.w400,
          height: textHeight,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: Size(0, isUrdu ? 42 : 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: TextStyle(
            fontFamily: primaryFont,
            fontFamilyFallback: fontFallbacks,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            height: textHeight,
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: Size(0, isUrdu ? 42 : 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: TextStyle(
            fontFamily: primaryFont,
            fontFamilyFallback: fontFallbacks,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            height: textHeight,
          ),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: Size(0, isUrdu ? 42 : 38),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          textStyle: TextStyle(
            fontFamily: primaryFont,
            fontFamilyFallback: fontFallbacks,
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            height: textHeight,
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        fillColor: const Color(0xFFF8F9FC),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: isUrdu ? 12 : 10,
        ),
        labelStyle: TextStyle(
          fontFamily: primaryFont,
          fontFamilyFallback: fontFallbacks,
          height: textHeight,
        ),
        hintStyle: TextStyle(
          fontFamily: primaryFont,
          fontFamilyFallback: fontFallbacks,
          height: textHeight,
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

      textTheme: TextTheme(
        bodyLarge: TextStyle(
          color: AppColors.textDark,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          height: textHeight,
        ),
        bodyMedium: TextStyle(
          color: AppColors.textDark,
          fontSize: 12.0,
          fontWeight: FontWeight.w400,
          height: textHeight,
        ),
        bodySmall: TextStyle(
          color: AppColors.textLight,
          fontSize: 11.5,
          fontWeight: FontWeight.w400,
          height: isUrdu ? 1.5 : 1.2,
        ),
        headlineMedium: TextStyle(
          color: AppColors.textDark,
          fontSize: 18.0,
          fontWeight: FontWeight.bold,
          height: textHeight,
        ),
        headlineSmall: TextStyle(
          color: AppColors.textDark,
          fontSize: 17.0,
          fontWeight: FontWeight.bold,
          height: textHeight,
        ),
        titleLarge: TextStyle(
          color: AppColors.textDark,
          fontSize: 15.0,
          fontWeight: FontWeight.bold,
          height: textHeight,
        ),
        titleMedium: TextStyle(
          color: AppColors.textDark,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          height: textHeight,
        ),
        titleSmall: TextStyle(
          color: AppColors.textDark,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          height: textHeight,
        ),
        labelLarge: TextStyle(
          color: AppColors.textLight,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          height: textHeight,
        ),
      ).apply(fontFamily: primaryFont, fontFamilyFallback: fontFallbacks),
    );
  }
}
