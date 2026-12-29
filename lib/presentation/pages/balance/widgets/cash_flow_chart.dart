import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/money/money.dart';

/// Seven days of net cash flow, one bar a day.
class CashFlowChart extends StatelessWidget {
  const CashFlowChart({super.key, required this.dailyFlowMinor});

  final Map<DateTime, int> dailyFlowMinor;

  static final DateFormat _weekday = DateFormat('E');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dates = dailyFlowMinor.keys.toList()..sort();

    final bars = <BarChartGroupData>[
      for (final (index, date) in dates.indexed)
        BarChartGroupData(
          x: index,
          barRods: [
            // The bar's height is a measurement, not an amount: major units.
            _rod((dailyFlowMinor[date] ?? 0).asMajorDouble, isDark: isDark),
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
        color: isDark ? AppColors.darkSurface : Colors.white,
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
                      _weekday.format(dates[index])[0],
                      style: TextStyle(
                        color: isDark ? Colors.white38 : Colors.black38,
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

  BarChartRodData _rod(double amount, {required bool isDark}) {
    return BarChartRodData(
      toY: amount,
      color: amount >= 0 ? AppColors.neon : Colors.redAccent,
      width: 12,
      borderRadius: BorderRadius.circular(AppSpacing.xs),
      backDrawRodData: BackgroundBarChartRodData(
        show: true,
        toY: amount.abs() * 1.2,
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.05),
      ),
    );
  }
}
