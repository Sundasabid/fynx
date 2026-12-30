import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../config/themes/theme_surfaces.dart';
import '../../../../core/utils/analytics_aggregator.dart';
import '../../../widgets/account_currency.dart';

/// This-period vs. previous-period expense total, with a delta indicator.
class SpendingComparison extends StatelessWidget {
  final PeriodComparison comparison;
  final String periodLabel;

  const SpendingComparison({
    super.key,
    required this.comparison,
    this.periodLabel = 'this period',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final delta = comparison.deltaPercent;
    final isUp = (delta ?? 0) > 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.compare_arrows_rounded,
                color: AppColors.neon,
                size: AppIconSize.dense,
              ),
              const SizedBox(width: AppSpacing.sm),
              // Flexible, or a large system font pushes the heading past
              // the card's own edge (audit H8).
              const Flexible(
                child: Text(
                  'SPENDING COMPARISON',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: AppColors.neon,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            context.money(comparison.currentMinor),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          Text('spent $periodLabel', style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          if (delta != null)
            Row(
              children: [
                Icon(
                  isUp
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  size: AppIconSize.dense,
                  color: isUp ? AppColors.danger : AppColors.neon,
                ),
                const SizedBox(width: 4),
                Text(
                  '${delta.abs().round()}% vs. previous period',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isUp ? AppColors.danger : AppColors.neon,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            )
          else
            Text(
              'No spending in the previous period to compare against.',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}
