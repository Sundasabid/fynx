import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import 'package:penny/core/money/money.dart';

class ForecastChart extends StatelessWidget {
  /// Both in minor units (paise). The chart converts to major units at
  /// each plotted point, because that is what the axis labels read.
  final List<int> actualDailySpendMinor;
  final int projectedMonthEndMinor;

  const ForecastChart({
    super.key,
    required this.actualDailySpendMinor,
    required this.projectedMonthEndMinor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (actualDailySpendMinor.isEmpty || actualDailySpendMinor.length < 3) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.show_chart_rounded,
              color: Colors.grey.withValues(alpha: 0.4),
              size: AppIconSize.lg,
            ),
            const SizedBox(height: 12),
            const Text(
              'Not enough data for a forecast yet.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        ),
      );
    }

    // Build cumulative actual spend
    final cumulativeActual = <FlSpot>[];
    var runningTotalMinor = 0;
    for (var i = 0; i < actualDailySpendMinor.length; i++) {
      runningTotalMinor += actualDailySpendMinor[i];
      cumulativeActual.add(
        FlSpot(i.toDouble(), runningTotalMinor.asMajorDouble),
      );
    }

    // Build projected line (from last actual point to projected month end)
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final dailyAvgMinor = runningTotalMinor ~/ actualDailySpendMinor.length;
    final projectedSpots = <FlSpot>[];
    var projectedRunningMinor = runningTotalMinor;
    for (var i = actualDailySpendMinor.length; i < daysInMonth; i++) {
      projectedRunningMinor += dailyAvgMinor;
      projectedSpots.add(
        FlSpot(i.toDouble(), projectedRunningMinor.asMajorDouble),
      );
    }

    // Add the bridge point
    if (projectedSpots.isNotEmpty) {
      projectedSpots.insert(
        0,
        FlSpot(
          actualDailySpendMinor.length.toDouble() - 1,
          runningTotalMinor.asMajorDouble,
        ),
      );
    }

    final maxY =
        (projectedSpots.isNotEmpty
            ? projectedSpots.last.y
            : runningTotalMinor.asMajorDouble) *
        1.15;
    final todayIndex = actualDailySpendMinor.length - 1;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.show_chart_rounded,
                    color: AppColors.neon,
                    size: AppIconSize.dense,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'SPENDING FORECAST',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                      color: AppColors.neon,
                    ),
                  ),
                ],
              ),
              if (projectedMonthEndMinor > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.neon.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    'Est. ${Money.format(projectedMonthEndMinor)} PKR',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.neon,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _legendDot(AppColors.neon, 'Actual Spend'),
              const SizedBox(width: 16),
              _legendDot(Colors.grey.withValues(alpha: 0.6), 'Fynx Projection'),
            ],
          ),
          const SizedBox(height: 32),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawHorizontalLine: true,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.grey.withValues(alpha: 0.1),
                    strokeWidth: 1,
                  ),
                  drawVerticalLine: false,
                ),
                extraLinesData: ExtraLinesData(
                  verticalLines: [
                    VerticalLine(
                      x: todayIndex.toDouble(),
                      color: AppColors.neon.withValues(alpha: 0.3),
                      strokeWidth: 2,
                      dashArray: [4, 4],
                      label: VerticalLineLabel(
                        show: true,
                        alignment: Alignment.topRight,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                        labelResolver: (line) => 'TODAY',
                      ),
                    ),
                  ],
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 7,
                      getTitlesWidget: (value, meta) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'Day ${value.toInt() + 1}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: (daysInMonth - 1).toDouble(),
                minY: 0,
                maxY: maxY,
                lineBarsData: [
                  LineChartBarData(
                    spots: cumulativeActual,
                    isCurved: true,
                    color: AppColors.neon,
                    barWidth: 4,
                    dotData: FlDotData(
                      show: true,
                      checkToShowDot: (spot, barData) => spot.x == todayIndex,
                      getDotPainter: (spot, percent, barData, index) =>
                          FlDotCirclePainter(
                            radius: 6,
                            color: AppColors.neon,
                            strokeWidth: 3,
                            strokeColor: Colors.white,
                          ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        colors: [
                          AppColors.neon.withValues(alpha: 0.2),
                          AppColors.neon.withValues(alpha: 0),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  if (projectedSpots.isNotEmpty)
                    LineChartBarData(
                      spots: projectedSpots,
                      isCurved: true,
                      color: Colors.grey.withValues(alpha: 0.4),
                      barWidth: 3,
                      dotData: FlDotData(show: false),
                      dashArray: [8, 4],
                    ),
                ],
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
                      return touchedBarSpots.map((barSpot) {
                        final isActual = barSpot.barIndex == 0;
                        final label = isActual ? 'Actual' : 'Projected';
                        return LineTooltipItem(
                          '$label\nDay ${barSpot.x.toInt() + 1}: ${barSpot.y.round()} PKR',
                          TextStyle(
                            color: isActual ? AppColors.neon : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.neon.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_rounded,
                  size: AppIconSize.dense,
                  color: AppColors.neon,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    runningTotalMinor > 0
                        ? 'Based on your recent habits, you are on track to '
                              'spend ~${Money.format(projectedMonthEndMinor)} '
                              'PKR by the end of this month.'
                        : 'Fynx needs a few more transactions to build a reliable spending forecast.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.grey,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
