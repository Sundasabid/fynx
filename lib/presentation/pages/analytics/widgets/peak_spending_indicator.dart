import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/analytics_aggregator.dart';
import 'package:penny/core/money/money.dart';

/// Highlights the single weekday the user spends the most on average — a
/// compact stat callout, not a full chart.
class PeakSpendingIndicator extends StatelessWidget {
  final WeekdayAverage? peak;

  const PeakSpendingIndicator({super.key, required this.peak});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final peakDay = peak;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.neon.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(
              Icons.event_rounded,
              color: AppColors.neon,
              size: AppIconSize.md,
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PEAK SPENDING DAY',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: AppColors.neon,
                  ),
                ),
                const SizedBox(height: 4),
                if (peakDay == null)
                  Text(
                    'Not enough data yet.',
                    style: theme.textTheme.bodyMedium,
                  )
                else
                  Text(
                    '${_weekdayName(peakDay.weekday)} — avg '
                    '${Money.format(peakDay.averageMinor)} PKR',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _weekdayName(int weekday) {
    // DateFormat.EEEE needs a real DateTime; 2026-03-02 is a Monday, so
    // offsetting from it lands on the right weekday name without needing
    // any extra weekday-name table of our own.
    final reference = DateTime(2026, 3, 2).add(Duration(days: weekday - 1));
    return DateFormat.EEEE().format(reference);
  }
}
