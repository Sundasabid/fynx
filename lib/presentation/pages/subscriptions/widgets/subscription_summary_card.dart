import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../widgets/account_currency.dart';

/// What the tracked bills add up to in an average month.
class SubscriptionSummaryCard extends StatelessWidget {
  const SubscriptionSummaryCard({required this.totalMonthlyMinor, super.key});

  final int totalMonthlyMinor;

  @override
  Widget build(BuildContext context) {
    final total = context.money(totalMonthlyMinor);

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppColors.neon.withValues(alpha: 0.3),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.neon.withValues(alpha: 0.15),
              spreadRadius: 4,
              blurRadius: 20,
            ),
          ],
        ),
        // One label for the pair, so a screen reader reads the figure with
        // the words that give it meaning instead of a bare number.
        child: Semantics(
          label: 'Monthly fixed costs, $total',
          excludeSemantics: true,
          child: Column(
            children: [
              const Text(
                'MONTHLY FIXED COSTS',
                textAlign: TextAlign.center,
                style: TextStyle(
                  letterSpacing: 1.5,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                // 42pt at a 2x system font is wider than a small phone.
                // Shrinking beats clipping for the one figure the screen
                // exists to state (CLAUDE.md §11).
                fit: BoxFit.scaleDown,
                child: Text(
                  total,
                  style: const TextStyle(
                    fontSize: 42,
                    fontWeight: FontWeight.bold,
                    color: AppColors.neon,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
