import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';
import '../../../../domain/entities/transaction.dart';

/// Two read-outs on how the window went.
class FinancialHighlights extends StatelessWidget {
  const FinancialHighlights({
    super.key,
    required this.savingsRate,
    required this.largestExpense,
    required this.symbol,
  });

  final double savingsRate;
  final TransactionEntity? largestExpense;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final largest = largestExpense;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          HighlightCard(
            title: 'Savings Rate',
            value: '${savingsRate.toStringAsFixed(1)}%',
            subtitle: savingsRate > 20 ? 'Great progress!' : 'Keep saving!',
            icon: Icons.savings_rounded,
            color: AppColors.neon,
          ),
          const SizedBox(width: AppSpacing.md),
          HighlightCard(
            title: 'Largest Expense',
            value: largest == null
                ? '—'
                : '$symbol ${Money.format(largest.amountMinor)}',
            subtitle: largest?.category ?? 'Nothing spent yet',
            icon: Icons.trending_down_rounded,
            color: Colors.orangeAccent,
          ),
        ],
      ),
    );
  }
}

/// One read-out: a figure, what it is, and a line on what it means.
class HighlightCard extends StatelessWidget {
  const HighlightCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: 160,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: AppIconSize.md),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }
}
