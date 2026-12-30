import 'package:flutter/material.dart';

import '../../../../core/money/money.dart';

/// The figure the person is about to move into the vault.
///
/// A [Wrap] rather than a [Row]: at twice the system font size a 72-point
/// figure and its currency symbol side by side overflowed a phone (audit
/// H24, CLAUDE.md §11).
class VaultDepositAmount extends StatelessWidget {
  const VaultDepositAmount({
    required this.amountMinor,
    required this.symbol,
    required this.color,
    super.key,
  });

  final int amountMinor;
  final String symbol;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shown = Money.format(amountMinor, showDecimals: false);

    return Semantics(
      label: 'Depositing $symbol$shown',
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 4,
        children: [
          Text(
            symbol,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: color.withValues(alpha: isDark ? 0.7 : 0.6),
            ),
          ),
          Text(
            shown,
            style: TextStyle(
              fontSize: 72,
              fontWeight: FontWeight.w900,
              color: color,
              letterSpacing: -2,
              shadows: [
                if (!isDark)
                  Shadow(
                    color: color.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
