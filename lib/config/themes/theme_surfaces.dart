import 'package:flutter/material.dart';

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
}
