import 'package:flutter/widgets.dart';

/// Maps the small, fixed set of icon codepoints used by category records
/// (see `CategoryEntity.defaultCategories`, and the single icon assigned to
/// user-created categories in `category_management_page.dart`) to
/// compile-time-const [IconData] values.
///
/// Category icon codepoints are stored as hex strings and were
/// previously parsed into an `int` at runtime and passed straight into
/// `IconData(...)`. That breaks `flutter build --release`'s icon
/// tree-shaking, which requires every `IconData` argument to be a
/// compile-time constant so it can determine which glyphs to keep. Since the
/// set of possible codepoints is small and known ahead of time, this switches
/// over the raw string instead of constructing an `IconData` dynamically —
/// any unrecognized code (e.g. old data, a future custom-icon feature) falls
/// back to [fallback] rather than crashing.
class CategoryIcons {
  CategoryIcons._();

  static const IconData fallback = IconData(
    0xe5cd,
    fontFamily: 'MaterialIcons',
  );

  static IconData fromCode(String? code) {
    switch (code) {
      case '0xe586':
        return const IconData(
          0xe586,
          fontFamily: 'MaterialIcons',
        ); // shopping_cart_rounded
      case '0xe532':
        return const IconData(
          0xe532,
          fontFamily: 'MaterialIcons',
        ); // restaurant_rounded
      case '0xe1d5':
        return const IconData(
          0xe1d5,
          fontFamily: 'MaterialIcons',
        ); // directions_car_rounded
      case '0xe59c':
        return const IconData(
          0xe59c,
          fontFamily: 'MaterialIcons',
        ); // shopping_bag_rounded
      case '0xe35d':
        return const IconData(
          0xe35d,
          fontFamily: 'MaterialIcons',
        ); // lightbulb_rounded
      case '0xe3c9':
        return const IconData(
          0xe3c9,
          fontFamily: 'MaterialIcons',
        ); // more_horiz_rounded
      case '0xe227':
        return const IconData(
          0xe227,
          fontFamily: 'MaterialIcons',
        ); // attach_money_rounded
      case '0xf0155':
        return const IconData(
          0xf0155,
          fontFamily: 'MaterialIcons',
        ); // work_outline_rounded
      case '0xe85d':
        return const IconData(
          0xe85d,
          fontFamily: 'MaterialIcons',
        ); // show_chart_rounded
      case '0xe8f6':
        return const IconData(
          0xe8f6,
          fontFamily: 'MaterialIcons',
        ); // card_giftcard_rounded
      case '0xe5cd':
        return fallback; // label_outline_rounded — default for user-created categories
      default:
        return fallback;
    }
  }
}
