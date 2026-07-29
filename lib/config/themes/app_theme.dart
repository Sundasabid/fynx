import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  /// Poppins for headings/titles/emphasis, Inter for everything else —
  /// applied across all 15 Material text roles so nothing silently falls
  /// back to the platform's default system font.
  static TextTheme _textTheme({
    required Color textColor,
    required Color mutedColor,
  }) {
    final base = GoogleFonts.interTextTheme();

    TextStyle heading(TextStyle? style, {FontWeight weight = FontWeight.bold}) {
      return GoogleFonts.poppins(
        color: textColor,
        fontWeight: weight,
        fontSize: style?.fontSize,
        letterSpacing: style?.letterSpacing,
        height: style?.height,
      );
    }

    TextStyle body(TextStyle? style, {Color? color, FontWeight? weight}) {
      return GoogleFonts.inter(
        color: color ?? textColor,
        fontWeight: weight ?? style?.fontWeight,
        fontSize: style?.fontSize,
        letterSpacing: style?.letterSpacing,
        height: style?.height,
      );
    }

    return base.copyWith(
      displayLarge: heading(base.displayLarge),
      displayMedium: heading(base.displayMedium),
      displaySmall: heading(base.displaySmall),
      headlineLarge: heading(base.headlineLarge, weight: FontWeight.w900),
      headlineMedium: heading(base.headlineMedium),
      headlineSmall: heading(base.headlineSmall, weight: FontWeight.w700),
      titleLarge: heading(base.titleLarge, weight: FontWeight.w600),
      titleMedium: heading(base.titleMedium, weight: FontWeight.w600),
      titleSmall: heading(base.titleSmall, weight: FontWeight.w600),
      bodyLarge: body(base.bodyLarge),
      bodyMedium: body(base.bodyMedium),
      bodySmall: body(base.bodySmall, color: mutedColor),
      labelLarge: body(base.labelLarge, weight: FontWeight.w600),
      labelMedium: body(base.labelMedium, color: mutedColor),
      labelSmall: body(base.labelSmall, color: mutedColor),
    );
  }

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.lightBg,
    colorScheme: const ColorScheme.light(
      primary: AppColors.neon,
      secondary: AppColors.neonSoft,
      surface: AppColors.lightSurface,
      error: AppColors.danger,
    ),
    dividerColor: AppColors.lightBorder,
    textTheme: _textTheme(
      textColor: AppColors.textOnLight,
      mutedColor: AppColors.textOnLightMuted,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.lightBg,
      elevation: 0,
      iconTheme: const IconThemeData(color: AppColors.textOnLight),
      titleTextStyle: GoogleFonts.poppins(
        color: AppColors.textOnLight,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.neon,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w700),
      ),
    ),
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.darkBg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.neon,
      secondary: AppColors.neonSoft,
      surface: AppColors.darkSurface,
      onSurface: AppColors.textOnDark,
      error: AppColors.danger,
      outline: AppColors.darkBorder,
    ),
    dividerColor: AppColors.darkBorder,
    textTheme: _textTheme(
      textColor: AppColors.textOnDark,
      mutedColor: AppColors.textOnDarkMuted,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.darkBg,
      elevation: 0,
      iconTheme: const IconThemeData(color: AppColors.textOnDark),
      titleTextStyle: GoogleFonts.poppins(
        color: AppColors.textOnDark,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.neon,
        foregroundColor: Colors.white,
        elevation: 8,
        shadowColor: AppColors.neon.withValues(alpha: 0.4),
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.darkSurface,
      hintStyle: GoogleFonts.inter(color: AppColors.textOnDarkMuted),
      prefixIconColor: AppColors.textOnDarkMuted,
      suffixIconColor: AppColors.textOnDarkMuted,
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.darkBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.darkBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.neon, width: 2),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.darkCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.darkBorder, width: 1),
      ),
    ),
  );
}
