import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';
import '../../../../domain/entities/budget.dart';

/// One category's budget: how much of it is gone, and a way to remove it.
///
/// Lifted out of [BudgetPlannerPage], which was 692 lines (audit M9).
class BudgetCategoryCard extends StatelessWidget {
  const BudgetCategoryCard({
    super.key,
    required this.budget,
    required this.onDelete,
  });

  final BudgetEntity budget;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final progressColor = budget.isExceeded
        ? AppColors.danger
        : (budget.isApproaching ? AppColors.warning : AppColors.neon);

    final muted = isDark
        ? AppColors.textOnDarkMuted
        : AppColors.textOnLightMuted;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131A21) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? const Color(0xFF1E272E) : const Color(0xFFF1F5F9),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Expanded: a long category name and the delete button together
              // ran off the right of the card at a large font (audit M12).
              Expanded(
                child: Text(
                  budget.category,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Delete the ${budget.category} budget',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: muted,
                  size: AppIconSize.md,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: budget.progress.clamp(0.0, 1.0),
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              minHeight: 8,
              // Colour alone says whether a budget is blown; a screen reader
              // needs the words (CLAUDE.md §11).
              semanticsLabel: budget.isExceeded
                  ? '${budget.category} budget exceeded'
                  : '${budget.category} budget used',
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'PKR ${Money.format(budget.spentMinor)} ',
                      style: TextStyle(
                        color: isDark ? Colors.white : AppColors.textOnLight,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    TextSpan(
                      text: 'spent',
                      style: TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Limit: ${Money.format(budget.limitMinor)}',
                style: TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
