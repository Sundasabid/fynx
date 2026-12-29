import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';

/// Income and expense for the chosen window, side by side.
class BalanceStatsRow extends StatelessWidget {
  const BalanceStatsRow({
    super.key,
    required this.incomeMinor,
    required this.expenseMinor,
    required this.symbol,
  });

  final int incomeMinor;
  final int expenseMinor;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: StatCard(
            title: 'INCOME',
            amountMinor: incomeMinor,
            symbol: symbol,
            icon: Icons.south_west_rounded,
            color: AppColors.neon,
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: StatCard(
            title: 'EXPENSE',
            amountMinor: expenseMinor,
            symbol: symbol,
            icon: Icons.north_east_rounded,
            color: Colors.redAccent,
          ),
        ),
      ],
    );
  }
}

/// One figure with its own icon and caption.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.title,
    required this.amountMinor,
    required this.symbol,
    required this.icon,
    required this.color,
  });

  final String title;

  /// In minor units (paise). See [Money].
  final int amountMinor;
  final String symbol;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          FittedBox(
            child: Text(
              '$symbol ${Money.format(amountMinor)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}
