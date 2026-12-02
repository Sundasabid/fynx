/// Fynx spacing / radius / icon-size tokens.
///
/// Central scale so screens stop inventing their own one-off numbers.
/// Colors are untouched — this file only standardizes shape and sizing.
class AppRadius {
  AppRadius._();

  /// Chips, segmented controls, small tags.
  static const double sm = 12;

  /// Buttons, inputs, standard cards/list rows.
  static const double md = 16;

  /// Feature cards, sheets, dialogs, hero surfaces.
  static const double lg = 20;

  /// Fully rounded — circular icon buttons, pill CTAs/badges.
  static const double pill = 999;
}

class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
}

class AppIconSize {
  AppIconSize._();

  /// Dense inline glyphs (inside chips/badges/small buttons).
  static const double dense = 16;

  /// Compact controls — circular icon buttons, list trailing chevrons.
  static const double sm = 20;

  /// Default UI icon size (app bars, nav, standard list leading icons).
  static const double md = 24;

  /// Section/feature icons.
  static const double lg = 32;

  /// Empty-state / illustrative icons. Reviewed per-usage, not a hard rule.
  static const double hero = 64;
}
