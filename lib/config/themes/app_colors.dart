// lib/src/app/theme/app_colors.dart
import 'package:flutter/material.dart';

/// FYNX color system.
/// - Neon green accent remains consistent across light/dark.
/// - Dark uses deep charcoal with subtle teal tint.
/// - Light uses clean off-white surfaces with the same neon accent.
class AppColors {
  AppColors._();

  // Brand / Accent
  static const Color neon = Color(0xFF18B27A); // Premium neon green
  static const Color neonSoft = Color(0xFF2ECC71);
  static const Color neonDark = Color(0xFF0D9E6D);

  /// The assistant's own accent, used with [neon] in its gradients. The one
  /// colour in the app that is not a green: it marks what Fynx said rather
  /// than what the user's money did.
  static const Color aiAccent = Color(0xFF00D2FF);

  // Dark theme base
  static const Color darkBg = Color(0xFF0B0E11); // Deep charcoal black
  static const Color darkSurface = Color(0xFF171C22);
  static const Color darkSurface2 = Color(0xFF232B35);
  static const Color darkCard = Color(0xFF1C252E);
  static const Color darkBorder = Color(0xFF2E3A47);

  // Light theme base
  static const Color lightBg = Color(0xFFF6F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurface2 = Color(0xFFF1F5F9);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);

  /// A pale green wash for a chosen or highlighted row on a light surface.
  static const Color neonTint = Color(0xFFE6F7F0);

  // Text
  static const Color textOnDark = Color(0xFFFFFFFF);
  static const Color textOnDarkMuted = Color(0xFF98A2B3);
  static const Color textOnLight = Color(0xFF101828);
  static const Color textOnLightMuted = Color(0xFF667085);

  // Status
  static const Color danger = Color(0xFFF04438);

  /// Between [warning] and [danger]: the third band of a four-band score,
  /// which needs a step the eye can tell from both of its neighbours.
  static const Color dangerSoft = Color(0xFFFF6B35);

  /// The colour of a 0-100 score, in four bands.
  ///
  /// One ladder rather than three: the credit factors, the credit
  /// preview card and the health ring each carried their own copy, so a
  /// change to where a band begins had to be made in three places and
  /// two of them would be forgotten.
  static Color forScore(int score) {
    if (score >= 75) return neon;
    if (score >= 50) return warning;
    // Between warning and danger on purpose: four bands need four
    // colours the eye can tell apart.
    if (score >= 25) return dangerSoft;
    return danger;
  }

  static const Color warning = Color(0xFFFDB022);
  static const Color info = Color(0xFF2E90FA);

  // Specific heatmap colors from image
  static const Color heatmapNone = Color(0xFF2E3539);
  static const Color heatmapLow = Color(0xFF18B27A);
  static const Color heatmapHigh = Color(0xFFF04438);

  static List<BoxShadow> neonGlow({
    double blur = 20,
    double spread = 1,
    double opacity = 0.25,
    Offset offset = const Offset(0, 4),
  }) {
    return [
      BoxShadow(
        color: neon.withValues(alpha: opacity),
        blurRadius: blur,
        spreadRadius: spread,
        offset: offset,
      ),
    ];
  }
}
