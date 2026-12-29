import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';

/// The dashed-looking "add one more" button at the foot of the budget list.
///
/// Lifted out of [BudgetPlannerPage], which was 692 lines (audit M9).
class AddBudgetButton extends StatelessWidget {
  const AddBudgetButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppColors.neon.withValues(alpha: isDark ? 0.2 : 0.15),
            width: 1.5,
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.neon,
              size: AppIconSize.md,
            ),
            SizedBox(width: AppSpacing.sm),
            // Flexible, so the label wraps inside the button rather than
            // running past its border at a large font (audit M12).
            Flexible(
              child: Text(
                'Add New Category Budget',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.neon,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
