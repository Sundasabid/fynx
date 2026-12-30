import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';
import 'app_dimens.dart';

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
      // Spelled out, because the Material defaults are plain black and a
      // grey of their own: widgets that read the scheme rather than ask
      // `isDark ?` have to find the app's own text colours here (audit L4).
      onSurface: AppColors.textOnLight,
      onSurfaceVariant: AppColors.textOnLightMuted,
      outline: AppColors.lightBorder,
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
      iconTheme: const IconThemeData(
        color: AppColors.textOnLight,
        size: AppIconSize.md,
      ),
      titleTextStyle: GoogleFonts.poppins(
        color: AppColors.textOnLight,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    iconTheme: const IconThemeData(
      color: AppColors.textOnLight,
      size: AppIconSize.md,
    ),
    inputDecorationTheme: _inputDecorationTheme(
      fill: AppColors.lightSurface2,
      border: AppColors.lightBorder,
      hint: AppColors.textOnLightMuted,
    ),
    elevatedButtonTheme: _elevatedButtonTheme(
      foreground: Colors.white,
      disabledForeground: Colors.white.withValues(alpha: 0.6),
    ),
    outlinedButtonTheme: _outlinedButtonTheme(
      foreground: AppColors.textOnLight,
      border: AppColors.lightBorder,
    ),
    textButtonTheme: _textButtonTheme(),
    cardTheme: _cardTheme(
      background: AppColors.lightCard,
      border: AppColors.lightBorder,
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
      onSurfaceVariant: AppColors.textOnDarkMuted,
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
      iconTheme: const IconThemeData(
        color: AppColors.textOnDark,
        size: AppIconSize.md,
      ),
      titleTextStyle: GoogleFonts.poppins(
        color: AppColors.textOnDark,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    iconTheme: const IconThemeData(
      color: AppColors.textOnDark,
      size: AppIconSize.md,
    ),
    inputDecorationTheme: _inputDecorationTheme(
      fill: AppColors.darkSurface,
      border: AppColors.darkBorder,
      hint: AppColors.textOnDarkMuted,
    ),
    elevatedButtonTheme: _elevatedButtonTheme(
      foreground: Colors.white,
      disabledForeground: Colors.white.withValues(alpha: 0.5),
    ),
    outlinedButtonTheme: _outlinedButtonTheme(
      foreground: AppColors.textOnDark,
      border: AppColors.darkBorder,
    ),
    textButtonTheme: _textButtonTheme(),
    cardTheme: _cardTheme(
      background: AppColors.darkCard,
      border: AppColors.darkBorder,
    ),
  );

  static ElevatedButtonThemeData _elevatedButtonTheme({
    required Color foreground,
    required Color disabledForeground,
  }) {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.neon,
        foregroundColor: foreground,
        disabledBackgroundColor: AppColors.neon.withValues(alpha: 0.35),
        disabledForegroundColor: disabledForeground,
        overlayColor: Colors.black.withValues(alpha: 0.08),
        elevation: 3,
        shadowColor: AppColors.neon.withValues(alpha: 0.35),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.lg,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ).copyWith(animationDuration: const Duration(milliseconds: 120)),
    );
  }

  static OutlinedButtonThemeData _outlinedButtonTheme({
    required Color foreground,
    required Color border,
  }) {
    return OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        disabledForegroundColor: foreground.withValues(alpha: 0.4),
        side: BorderSide(color: border, width: 1),
        overlayColor: AppColors.neon.withValues(alpha: 0.08),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxl,
          vertical: AppSpacing.lg,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  static TextButtonThemeData _textButtonTheme() {
    return TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.neon,
        disabledForegroundColor: AppColors.neon.withValues(alpha: 0.4),
        overlayColor: AppColors.neon.withValues(alpha: 0.08),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        textStyle: GoogleFonts.poppins(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  static CardThemeData _cardTheme({
    required Color background,
    required Color border,
  }) {
    return CardThemeData(
      color: background,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: border, width: 1),
      ),
    );
  }

  static InputDecorationTheme _inputDecorationTheme({
    required Color fill,
    required Color border,
    required Color hint,
  }) {
    return InputDecorationTheme(
      filled: true,
      fillColor: fill,
      hintStyle: GoogleFonts.inter(color: hint),
      prefixIconColor: hint,
      suffixIconColor: hint,
      contentPadding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xl,
        horizontal: AppSpacing.lg,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.neon, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.danger, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
      ),
    );
  }
}
