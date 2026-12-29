import 'package:flutter/material.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../money/money.dart';

/// The big figure at the top of an add-transaction form, and the way in to
/// changing it.
///
/// A FittedBox around the figure, which the two hand-rolled copies did not
/// have: at the display-small size this draws it in, a seven-digit amount
/// is wider than the card and the Row could only overflow (audit M12).
class AmountDisplay extends StatelessWidget {
  const AmountDisplay({
    super.key,
    required this.amountMinor,
    required this.onTap,
    this.label = 'Amount',
    this.currencyCode = 'PKR',
  });

  /// In minor units (paise). See [Money].
  final int amountMinor;
  final VoidCallback onTap;
  final String label;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.brightness == Brightness.dark
        ? AppColors.textOnDarkMuted
        : AppColors.textOnLightMuted;

    return Semantics(
      button: true,
      label: '$label, $currencyCode ${Money.format(amountMinor)}',
      hint: 'Change the amount',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 30),
          decoration: BoxDecoration(
            color: AppColors.neon.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.neon.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: muted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      currencyCode,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: muted,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      Money.format(amountMinor),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: AppColors.neon,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
