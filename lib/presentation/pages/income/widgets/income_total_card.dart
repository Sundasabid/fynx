import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';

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
          colors: [Color(0xFF2E7D32), Color(0xFF4CAF50)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4CAF50).withValues(alpha: 0.3),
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
                    _MonthStepper(
                      month: selectedMonth,
                      onPrevious: onPreviousMonth,
                      onNext: onNextMonth,
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _RangeToggle(isAllTime: isAllTime, onTap: onToggleRange),
                  if (!isAllTime && percentChange != 0) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _TrendChip(percentChange: percentChange),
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

/// Back and forward a month, either side of the month's name.
class _MonthStepper extends StatelessWidget {
  const _MonthStepper({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // These were 16pt icons in a bare InkWell: a 16x16 tap target,
            // unlabelled, on the control that decides which month the whole
            // screen is about (audit M12). The glyph is still small; what
            // changed is the area around it and that a screen reader can now
            // say what it does.
            _StepperButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Previous month',
              onPressed: onPrevious,
            ),
            // scaleDown, not a clamp and not an ellipsis: the label is
            // full size whenever it fits, and shrinks only on the phones and
            // font sizes where nothing else would.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  DateFormat('MMM yyyy').format(month).toUpperCase(),
                  maxLines: 1,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
            _StepperButton(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Next month',
              onPressed: onNext,
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, color: Colors.white, size: 18),
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      // The hit area, not the glyph. `padded` would be undone by any
      // enclosing visual density, so the floor is set explicitly
      // (CLAUDE.md §11).
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    );
  }
}

/// Switches the total between this month and all time.
class _RangeToggle extends StatelessWidget {
  const _RangeToggle({required this.isAllTime, required this.onTap});

  final bool isAllTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: isAllTime
          ? 'Showing all time. Switch to this month'
          : 'Showing one month. Switch to all time',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        // The chip is 22pt tall by design. The transparent padding around it
        // brings the tap area to 48 without changing how it looks
        // (CLAUDE.md §11).
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: isAllTime ? 0.3 : 0.1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: Text(
              isAllTime ? 'ALL TIME' : 'MONTHLY',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How this month compares with the one before it.
class _TrendChip extends StatelessWidget {
  const _TrendChip({required this.percentChange});

  final double percentChange;

  @override
  Widget build(BuildContext context) {
    final isUp = percentChange >= 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUp ? Icons.trending_up : Icons.trending_down,
            color: Colors.white,
            size: 14,
          ),
          const SizedBox(width: 4),
          Text(
            '${percentChange.abs().toStringAsFixed(1)}%',
            // The icon alone would carry the meaning for a sighted user and
            // nothing at all for a screen reader (CLAUDE.md §11).
            semanticsLabel: isUp
                ? '${percentChange.abs().toStringAsFixed(1)} percent more than last month'
                : '${percentChange.abs().toStringAsFixed(1)} percent less than last month',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
