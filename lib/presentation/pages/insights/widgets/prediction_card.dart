import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/analytics_aggregator.dart';
import '../../../../domain/entities/transaction.dart';

/// Always-available month-end spending projection — unlike the generic
/// insight feed's "Month-End Projection" entry (only appears when the
/// insight engine decides the projection is significantly above average),
/// this always computes and shows something, the same way the Co-Pilot
/// tab's `ForecastChart` always does, using the same daily-average formula.
class PredictionCard extends StatelessWidget {
  final List<TransactionEntity> transactions;

  const PredictionCard({super.key, required this.transactions});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = DateTime.now();

    // Last 4 months: the first 3 are complete (the comparison baseline),
    // the last is the current, in-progress month.
    final months = AnalyticsAggregator.monthlyTrends(transactions, months: 4, now: now);
    final currentMonth = months.last;
    final priorMonths = months.take(3).where((m) => m.expense > 0).toList();

    final elapsedDays = now.day;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

    if (currentMonth.expense <= 0 || elapsedDays < 3) {
      return _card(
        isDark,
        child: Text(
          'Add a few more transactions this month and Fynx will project your month-end spend.',
          style: theme.textTheme.bodySmall,
        ),
      );
    }

    final dailyAvg = currentMonth.expense / elapsedDays;
    final projected = dailyAvg * daysInMonth;
    final baseline = priorMonths.isEmpty
        ? null
        : priorMonths.fold<double>(0, (s, m) => s + m.expense) / priorMonths.length;
    final diff = baseline == null ? null : projected - baseline;
    final isOverBaseline = (diff ?? 0) > 0;

    return _card(
      isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${projected.round()} PKR',
            style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          Text('projected by month-end', style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          if (baseline != null)
            Row(
              children: [
                Icon(
                  isOverBaseline ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                  size: AppIconSize.dense,
                  color: isOverBaseline ? AppColors.danger : AppColors.neon,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${diff!.abs().round()} PKR ${isOverBaseline ? 'above' : 'below'} your recent 3-month average',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isOverBaseline ? AppColors.danger : AppColors.neon,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            )
          else
            Text('Not enough history yet to compare against.', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _card(bool isDark, {required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.insights_rounded, color: AppColors.neon, size: AppIconSize.dense),
              SizedBox(width: AppSpacing.sm),
              Text(
                'SPENDING PREDICTION',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.5, color: AppColors.neon),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          child,
        ],
      ),
    );
  }
}
