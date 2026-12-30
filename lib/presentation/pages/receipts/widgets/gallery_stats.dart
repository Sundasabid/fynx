import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/money/money.dart';
import '../../../widgets/account_currency.dart';

/// What the gallery has loaded: how many receipts, and what they come to.
///
/// These are not lifetime figures and no longer read as though they were.
/// With paging the screen holds the pages fetched so far, so after one page
/// of a hundred receipts the old header stated "Receipts 20" and a
/// "Total Spend" of those twenty as settled fact. A trailing `+` and a
/// spelled-out label for a screen reader say what the number is. A real
/// lifetime total needs a server-side aggregate, which the API does not
/// return yet (audit H17).
class GalleryStats extends StatelessWidget {
  const GalleryStats({
    required this.count,
    required this.totalMinor,
    required this.hasMore,
    super.key,
  });

  final int count;

  /// In minor units (paise). See [Money].
  final int totalMinor;

  /// Whether more pages are still to come.
  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    final more = hasMore ? '+' : '';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatCard(
              title: hasMore ? 'Receipts loaded' : 'Receipts',
              value: '$count$more',
              icon: Icons.receipt_long_rounded,
              semanticValue: hasMore
                  ? '$count receipts loaded so far, with more to load'
                  : '$count receipts',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              title: hasMore ? 'Spend loaded' : 'Total spend',
              value: '${context.money(totalMinor)}$more',
              icon: Icons.payments_rounded,
              highlight: true,
              semanticValue: hasMore
                  ? '${context.money(totalMinor)} across the receipts '
                        'loaded so far, with more to load'
                  : '${context.money(totalMinor)} in total',
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.semanticValue,
    this.highlight = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final String semanticValue;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.neon.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.neon, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isDark
                  ? AppColors.textOnDarkMuted
                  : AppColors.textOnLightMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Semantics(
            label: semanticValue,
            excludeSemantics: true,
            child: Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: highlight
                    ? AppColors.neon
                    : (isDark ? Colors.white : AppColors.textOnLight),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
