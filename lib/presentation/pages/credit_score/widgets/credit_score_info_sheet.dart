import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// Explains the methodology in one place instead of cluttering the main
/// page — tap-to-reveal keeps the primary view calm and scannable.
class CreditScoreInfoSheet extends StatelessWidget {
  const CreditScoreInfoSheet({super.key});

  static const _rows = [
    (
      'Income Regularity',
      '25%',
      'How consistently income lands, and how stable the amounts are, over the last 6 months.',
    ),
    (
      'Spending Discipline',
      '20%',
      'Whether spending stays within your Budgets, and how expenses compare to income.',
    ),
    (
      'Savings Rate',
      '20%',
      'How much of your all-time income you\'ve moved into Saving Vaults.',
    ),
    (
      'Bill Payments',
      '20%',
      'How regularly your recurring bills repeat, based on your transaction history.',
    ),
    (
      'Debt Exposure',
      '15%',
      'Outstanding borrowed debt compared to your income.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.only(
        left: AppSpacing.xxl,
        right: AppSpacing.xxl,
        top: AppSpacing.xxl,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xxl,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        // 28: intentional larger "hero" sheet radius, matches other bottom
        // sheets across the app (e.g. budget_planner_page, add_purchase_sheet).
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: AppSpacing.huge,
                height: AppSpacing.xs,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            const Text(
              'How this is calculated',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Your score updates automatically from the data Penny already has — no forms, no uploads. '
              'Nothing is guessed: any factor without enough history yet is left out until it has data.',
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: isDark
                    ? AppColors.textOnDarkMuted
                    : AppColors.textOnLightMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            for (final row in _rows) _methodRow(isDark, row.$1, row.$2, row.$3),
          ],
        ),
      ),
    );
  }

  Widget _methodRow(bool isDark, String title, String weight, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            alignment: Alignment.centerLeft,
            child: Text(
              weight,
              style: const TextStyle(
                color: AppColors.neon,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: isDark ? Colors.white : AppColors.textOnLight,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: isDark
                        ? AppColors.textOnDarkMuted
                        : AppColors.textOnLightMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
