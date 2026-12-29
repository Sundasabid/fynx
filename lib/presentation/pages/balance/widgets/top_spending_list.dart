import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/utils/category_icons.dart';
import '../../../../domain/entities/category.dart';

/// Where the money went, biggest first.
class TopSpendingList extends StatelessWidget {
  const TopSpendingList({
    super.key,
    required this.totalsByCategory,
    required this.categories,
    required this.symbol,
  });

  /// Category name to the amount spent on it, in minor units.
  final Map<String, int> totalsByCategory;

  /// The user's categories, for each one's own icon and colour. A name with
  /// no category behind it still gets a row — the spending happened.
  final List<CategoryEntity> categories;

  final String symbol;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final entry in totalsByCategory.entries)
          _CategoryRow(
            key: ValueKey(entry.key),
            name: entry.key,
            amountMinor: entry.value,
            category: categories.where((c) => c.name == entry.key).firstOrNull,
            symbol: symbol,
          ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    super.key,
    required this.name,
    required this.amountMinor,
    required this.category,
    required this.symbol,
  });

  final String name;
  final int amountMinor;
  final CategoryEntity? category;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hex = category?.colorHex;
    final colour = hex == null
        ? Colors.grey
        : Color(int.parse(hex.replaceFirst('0x', ''), radix: 16));

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: colour.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              CategoryIcons.fromCode(category?.iconCodePoint),
              color: colour,
              size: AppIconSize.sm,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          // The figure gives way before the name does: seven digits beside a
          // long category name is wider than a phone (audit M12).
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '$symbol ${Money.format(amountMinor)}',
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
