import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';
import '../../../../core/utils/local_dates.dart';
import '../../../../config/themes/theme_surfaces.dart';

/// Seven days of net cash flow, one bar a day.
class CashFlowChart extends StatelessWidget {
  const CashFlowChart({super.key, required this.dailyFlowMinor});

  final Map<DateTime, int> dailyFlowMinor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = dailyFlowMinor.keys.toList()..sort();

    final bars = <BarChartGroupData>[
      for (final (index, date) in dates.indexed)
        BarChartGroupData(
          x: index,
          barRods: [
            // The bar's height is a measurement, not an amount: major units.
            _rod((dailyFlowMinor[date] ?? 0).asMajorDouble, theme: theme),
          ],
        ),
    ];
    final tallest = bars.isEmpty
        ? 0.0
        : bars
              .map((g) => g.barRods.first.toY.abs())
              .reduce((a, b) => a > b ? a : b);

    return Container(
      height: 200,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.fieldSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: theme.dividerColor),
      ),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: bars.isEmpty ? 100 : tallest * 1.3,
          minY: bars.isEmpty ? -100 : tallest * -1.3,
          barGroups: bars,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= dates.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      LocalDates.format(dates[index], 'E')[0],
                      style: TextStyle(
                        color: theme.inkFaint,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  BarChartRodData _rod(double amount, {required ThemeData theme}) {
    return BarChartRodData(
      toY: amount,
      color: amount >= 0 ? AppColors.neon : Colors.redAccent,
      width: 12,
      borderRadius: BorderRadius.circular(AppSpacing.xs),
      backDrawRodData: BackgroundBarChartRodData(
        show: true,
        toY: amount.abs() * 1.2,
        color: theme.ink.withValues(alpha: 0.05),
      ),
    );
  }
}
