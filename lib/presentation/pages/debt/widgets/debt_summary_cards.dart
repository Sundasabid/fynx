import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../widgets/account_currency.dart';

/// What is owed to the person, and what they owe.
class DebtSummaryCards extends StatelessWidget {
  const DebtSummaryCards({
    required this.lendedMinor,
    required this.borrowedMinor,
    super.key,
  });

  final int lendedMinor;
  final int borrowedMinor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _SummaryCard(
                label: 'LENDED',
                amountMinor: lendedMinor,
                color: AppColors.neon,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryCard(
                label: 'BORROWED',
                amountMinor: borrowedMinor,
                color: Colors.orangeAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.amountMinor,
    required this.color,
  });

  final String label;
  final int amountMinor;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // The currency was missing entirely here: a figure on a screen about
    // money owed, with nothing to say what it is in (audit H18).
    final shown = context.money(amountMinor, showDecimals: false);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: color.withValues(alpha: 0.1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: color.withValues(alpha: 0.6),
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              shown,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "ACTIVE DEBTS" and how many there are.
class DebtSectionHeader extends StatelessWidget {
  const DebtSectionHeader({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? Colors.white : Colors.black;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      // A Wrap rather than a Row of Flexibles: at a large system font these
      // two labels together are wider than a phone (audit M12/M13).
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Text(
            'ACTIVE DEBTS',
            style: TextStyle(
              color: ink.withValues(alpha: 0.38),
              fontSize: 12,
              letterSpacing: 2,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            count == 1 ? '1 Item' : '$count Items',
            style: TextStyle(color: ink.withValues(alpha: 0.24), fontSize: 10),
          ),
        ],
      ),
    );
  }
}
