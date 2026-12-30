import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';
import '../../../widgets/account_currency.dart';

/// The green card at the top of the budget screen: what is left across every
/// category, against the limit and the month's income.
///
/// Lifted out of [BudgetPlannerPage], which was 692 lines (audit M9).
class BudgetSummaryCard extends StatelessWidget {
  const BudgetSummaryCard({
    super.key,
    required this.totalLimitMinor,
    required this.totalSpentMinor,
    this.incomeMinor = 0,
  });

  /// All in minor units (paise). See [Money].
  final int totalLimitMinor;
  final int totalSpentMinor;
  final int incomeMinor;

  @override
  Widget build(BuildContext context) {
    final remainingMinor = totalLimitMinor - totalSpentMinor;
    final progress = totalLimitMinor > 0
        ? (totalSpentMinor / totalLimitMinor)
        : 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: AppColors.neon,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppColors.neon.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Remaining Budget',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                context.currencyCode,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // A 36pt figure plus a large system font plus seven digits fits
              // no phone. Shrinking the number beats clipping it (audit M12).
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Money.format(remainingMinor),
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 10,
              semanticsLabel: 'Budget used',
            ),
          ),
          const SizedBox(height: 14),
          // Wrap, not a Row: at a large font the two figures together are
          // wider than the card, and a Row could only overflow (audit M12).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              _Figure(label: 'Limit', amountMinor: totalLimitMinor),
              if (incomeMinor > 0)
                _Figure(label: 'Income', amountMinor: incomeMinor),
            ],
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.amountMinor});

  final String label;
  final int amountMinor;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label: ${Money.format(amountMinor)}',
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.9),
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
