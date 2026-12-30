import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The surfaces a widget asks the theme for by name.
///
/// Both themes set `cardTheme.color`, so the fallback never fires; it is
/// there because reaching for `!` on a theme field is a promise this code
/// cannot keep if the theme is ever handed in from outside (CLAUDE.md
/// "never use `!` without being sure").
extension FynxSurfaces on ThemeData {
  /// What a card, a sheet or a tile sits on.
  ///
  /// Replaces `isDark ? AppColors.darkCard : Colors.white`, written out in
  /// thirty-eight widgets: the same decision the theme had already made
  /// (audit L4).
  Color get cardSurface => cardTheme.color ?? colorScheme.surface;

  /// What a text field, a chip or a sheet's own panel sits on.
  ///
  /// Replaces `isDark ? AppColors.darkSurface : Colors.white` (audit L4).
  Color get fieldSurface => colorScheme.surface;

  /// Plain white on a dark theme, plain black on a light one.
  ///
  /// The base a widget tints a surface with — `ink.withValues(alpha: 0.05)`
  /// for a glass panel, and so on. It is not a text colour: for text the
  /// scheme has `onSurface` and `onSurfaceVariant`.
  Color get ink => brightness == Brightness.dark ? Colors.white : Colors.black;

  /// Ink at 38%: a hint, a disabled glyph, an empty field's icon.
  Color get inkFaint => ink.withValues(alpha: 0.38);

  /// The two ends of a loading shimmer, light enough to read as motion
  /// rather than as content.
  Color get shimmerBase =>
      ink.withValues(alpha: brightness == Brightness.dark ? 0.10 : 0.12);

  /// The crest of that shimmer.
  Color get shimmerHighlight =>
      ink.withValues(alpha: brightness == Brightness.dark ? 0.24 : 0.26);

  /// Black on a dark theme, white on a light one: the reverse of [ink],
  /// for a glyph sitting on an accent-filled shape.
  Color get inkInverse =>
      brightness == Brightness.dark ? Colors.black : Colors.white;

  /// A panel inside a card — a step away from the card it sits on.
  Color get panelSurface => brightness == Brightness.dark
      ? AppColors.darkSurface2
      : AppColors.lightSurface2;

  /// The wash behind a chosen row: a pale green on light, a raised card on
  /// dark, since a green wash that pale is invisible there.
  Color get selectedSurface =>
      brightness == Brightness.dark ? AppColors.darkCard : AppColors.neonTint;

  /// The accent as text or an icon reads it.
  ///
  /// The neon green is mixed for a dark background; on white it has to go
  /// a shade darker to stay legible, which three widgets each decided for
  /// themselves (audit L4).
  Color get accentInk =>
      brightness == Brightness.dark ? AppColors.neon : AppColors.neonDark;

  /// What the bottom navigation bar sits on: the deepest surface on dark,
  /// plain white on light, neither of which is the scaffold's own colour.
  Color get navSurface =>
      brightness == Brightness.dark ? AppColors.darkBg : Colors.white;
}
