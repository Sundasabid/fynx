import 'package:flutter/material.dart';

/// The answer to "which category?".
///
/// Its own type because the sheet used to return `String?`, which gave
/// "All Categories" and "I dismissed the sheet" the same value — so swiping
/// the sheet away silently cleared the filter (audit H28).
sealed class CategoryChoice {
  const CategoryChoice();
}

/// Show every category.
class AllCategories extends CategoryChoice {
  const AllCategories();
}

/// Show one.
class OneCategory extends CategoryChoice {
  const OneCategory(this.name);

  final String name;
}

/// Asks which category to filter the history by.
///
/// Returns null only when the sheet was dismissed without an answer.
Future<CategoryChoice?> showCategoryFilterSheet(
  BuildContext context, {
  required List<String> categories,
}) {
  return showModalBottomSheet<CategoryChoice>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: const Text('All Categories'),
            onTap: () => Navigator.of(sheetContext).pop(const AllCategories()),
          ),
          for (final name in categories)
            ListTile(
              title: Text(name),
              onTap: () => Navigator.of(sheetContext).pop(OneCategory(name)),
            ),
        ],
      ),
    ),
  );
}
