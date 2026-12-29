import 'package:flutter/material.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/controls/month_stepper.dart';
import '../../../../core/widgets/controls/range_toggle.dart';
import '../../../../core/widgets/controls/trend_chip.dart';
import '../../../../config/themes/app_colors.dart';

/// The green header card on the income screen: the total, which month or
/// range it covers, and how it compares with the month before.
///
/// Lifted out of [IncomeOverviewPage], which was 436 lines with this card
/// nested eight levels deep inside its build method (audit M9). Everything
/// it needs is passed in, so it has no state of its own and rebuilds only
/// when one of these values changes.
class IncomeTotalCard extends StatelessWidget {
  const IncomeTotalCard({
    super.key,
    required this.totalIncomeMinor,
    required this.symbol,
    required this.isAllTime,
    required this.selectedMonth,
    required this.percentChange,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onToggleRange,
  });

  final int totalIncomeMinor;
  final String symbol;

  /// True when the total covers everything rather than [selectedMonth].
  final bool isAllTime;
  final DateTime selectedMonth;

  /// Month over month, as a percentage. Ignored when [isAllTime].
  final double percentChange;

  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onToggleRange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.neonDark, AppColors.neon],
        ),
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
          // A Wrap, not a Row: at a large system font the label block and
          // the range toggle together are wider than any phone, and a Row
          // can only overflow. This lets the toggle drop to its own line
          // and gives the month stepper the full width (audit M12/M13).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.start,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOTAL INCOME',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  if (!isAllTime)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: _Pill(
                        child: MonthStepper(
                          month: selectedMonth,
                          onPrevious: onPreviousMonth,
                          onNext: onNextMonth,
                        ),
                      ),
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  RangeToggle(isAllTime: isAllTime, onTap: onToggleRange),
                  if (!isAllTime && percentChange != 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    TrendChip(percentChange: percentChange),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                symbol,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // A 36pt figure plus a large system font plus seven digits does
              // not fit any phone. Shrinking the number is better than
              // clipping it or wrapping a total across two lines.
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Money.format(totalIncomeMinor, showDecimals: false),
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
        ],
      ),
    );
  }
}

/// The translucent capsule the month stepper sits in on this card.
class _Pill extends StatelessWidget {
  const _Pill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
  }
}
