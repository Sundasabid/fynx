import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/money/money.dart';
import '../../../../domain/entities/spend_forecast.dart';
import '../../../widgets/account_currency.dart';

/// The two lines: what has been spent, and where the month is heading.
///
/// It only draws. Every figure it plots is worked out by [SpendForecast],
/// off the widget tree, so nothing here is recomputed when the card rebuilds
/// (CLAUDE.md §1).
class ForecastLineChart extends StatelessWidget {
  const ForecastLineChart({required this.forecast, super.key});

  final SpendForecast forecast;

  /// The chart is drawn in major units, because that is what the tooltip and
  /// the axis read.
  List<FlSpot> get _actualSpots => [
    for (var day = 0; day < forecast.cumulativeMinor.length; day++)
      FlSpot(day.toDouble(), forecast.cumulativeMinor[day].asMajorDouble),
  ];

  /// The projection starts on the last real day, so the two lines meet
  /// instead of leaving a gap.
  List<FlSpot> get _projectedSpots {
    if (forecast.projectedMinor.isEmpty) return const [];
    final start = forecast.todayIndex;

    return [
      FlSpot(start.toDouble(), forecast.spentSoFarMinor.asMajorDouble),
      for (var i = 0; i < forecast.projectedMinor.length; i++)
        FlSpot(
          (start + 1 + i).toDouble(),
          forecast.projectedMinor[i].asMajorDouble,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color ?? Colors.grey;
    final projection = muted.withValues(alpha: 0.4);
    final todayIndex = forecast.todayIndex;

    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) =>
                FlLine(color: theme.dividerColor, strokeWidth: 1),
          ),
          extraLinesData: ExtraLinesData(
            verticalLines: [
              VerticalLine(
                x: todayIndex.toDouble(),
                color: AppColors.neon.withValues(alpha: 0.3),
                strokeWidth: 2,
                dashArray: const [4, 4],
                label: VerticalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: TextStyle(
                    color: muted,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                  labelResolver: (line) => 'TODAY',
                ),
              ),
            ],
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 7,
                getTitlesWidget: (value, meta) => Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Day ${value.toInt() + 1}',
                    style: TextStyle(fontSize: 10, color: muted),
                  ),
                ),
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          minX: 0,
          maxX: (forecast.daysInMonth - 1).toDouble(),
          minY: 0,
          maxY: forecast.ceilingMinor.asMajorDouble,
          lineBarsData: [
            LineChartBarData(
              spots: _actualSpots,
              isCurved: true,
              color: AppColors.neon,
              barWidth: 4,
              dotData: FlDotData(
                checkToShowDot: (spot, barData) => spot.x == todayIndex,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                      radius: 6,
                      color: AppColors.neon,
                      strokeWidth: 3,
                      strokeColor: theme.scaffoldBackgroundColor,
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
            if (_projectedSpots.isNotEmpty)
              LineChartBarData(
                spots: _projectedSpots,
                isCurved: true,
                color: projection,
                barWidth: 3,
                dotData: const FlDotData(show: false),
                dashArray: const [8, 4],
              ),
          ],
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipItems: (touchedBarSpots) => [
                for (final spot in touchedBarSpots)
                  LineTooltipItem(
                    '${spot.barIndex == 0 ? 'Actual' : 'Projected'}\n'
                    'Day ${spot.x.toInt() + 1}: '
                    '${context.money(Money.fromMajor(spot.y))}',
                    TextStyle(
                      color: spot.barIndex == 0
                          ? AppColors.neon
                          : Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
