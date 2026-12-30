import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../config/themes/theme_surfaces.dart';
import '../../../../domain/entities/budget.dart';
import '../../../widgets/account_currency.dart';

/// "How much can I spend today without breaking my budgets" — total
/// remaining budget across every category, divided by the days left in the
/// month. Uses `BudgetEntity.remaining`, the same source of truth the
/// Budget Planner screen itself already uses, so this always agrees with
/// what the user sees there.
class SafeToSpendWidget extends StatelessWidget {
  final List<BudgetEntity> budgets;

  const SafeToSpendWidget({super.key, required this.budgets});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
          const Row(
            children: [
              Icon(
                Icons.wallet_rounded,
                color: AppColors.neon,
                size: AppIconSize.dense,
              ),
              SizedBox(width: AppSpacing.sm),
              // Expanded, or the label runs off the right of the card at a
              // large system font (audit M12).
              Expanded(
                child: Text(
                  'SAFE TO SPEND TODAY',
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
          if (budgets.isEmpty)
            Text(
              'Set a monthly budget to see how much you can safely spend each day.',
              style: theme.textTheme.bodySmall,
            )
          else
            _Figures(budgets: budgets),
        ],
      ),
    );
  }
}

/// A widget class rather than a `Widget _content()` helper, so it rebuilds on
/// its own and can read the account's currency from the tree (CLAUDE.md §10).
class _Figures extends StatelessWidget {
  const _Figures({required this.budgets});

  final List<BudgetEntity> budgets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = (daysInMonth - now.day + 1).clamp(1, daysInMonth);

    final totalRemainingMinor = budgets.fold<int>(
      0,
      (total, b) => total + b.remainingMinor,
    );
    final anyExceeded = budgets.any((b) => b.isExceeded);
    final safePerDayMinor = totalRemainingMinor <= 0
        ? 0
        : totalRemainingMinor ~/ daysLeft;

    if (anyExceeded && totalRemainingMinor <= 0) {
      return Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.danger,
            size: AppIconSize.md,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'Your budgets are already used up for this month.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${context.money(safePerDayMinor)} / day',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          '${context.money(totalRemainingMinor)} left across '
          '${budgets.length} budget${budgets.length == 1 ? '' : 's'}, '
          '$daysLeft day${daysLeft == 1 ? '' : 's'} remaining this month',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
