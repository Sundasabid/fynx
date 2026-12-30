import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/theme_surfaces.dart';
import '../../../../core/utils/local_dates.dart';
import '../../../../domain/entities/challenge_month.dart';

/// Challenges taken and finished, month by month.
///
/// Two faults this replaces (audit H16): the bars were capped at a fixed
/// `maxY: 5`, so a month with more than five challenges was drawn as five
/// and read as five; and the months came from [ChallengeMonth], which keys
/// by year as well, so last December is no longer counted in this one.
class ChallengeTrendChart extends StatelessWidget {
  const ChallengeTrendChart({required this.months, super.key});

  final List<ChallengeMonth> months;

  /// Keeps one lone challenge from filling the whole chart. Above this the
  /// ceiling follows the data.
  static const double _minimumCeiling = 4;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final busiest = months.fold<int>(
      0,
      (most, m) => m.total > most ? m.total : most,
    );
    final ceiling = busiest < _minimumCeiling
        ? _minimumCeiling
        : busiest.toDouble();

    return Container(
      height: 220,
      padding: const EdgeInsets.fromLTRB(10, 24, 24, 10),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Semantics(
        label: _summary(),
        child: ExcludeSemantics(
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: ceiling,
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final month = months[group.x];
                    return BarTooltipItem(
                      rodIndex == 0
                          ? '${month.total} taken on'
                          : '${month.completed} finished',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= months.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          LocalDates.format(months[index].month, 'MMM'),
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                    reservedSize: 30,
                  ),
                ),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
              ),
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              barGroups: [
                for (final (index, month) in months.indexed)
                  BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: month.total.toDouble(),
                        color: Colors.grey.withValues(
                          alpha: isDark ? 0.2 : 0.1,
                        ),
                        width: 14,
                        borderRadius: BorderRadius.circular(4),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: ceiling,
                          color: Colors.transparent,
                        ),
                      ),
                      BarChartRodData(
                        toY: month.completed.toDouble(),
                        color: AppColors.neon,
                        width: 14,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A chart is a picture to a screen reader. This reads it out instead.
  String _summary() {
    if (months.every((m) => m.total == 0)) {
      return 'Completion trend: no challenges in the last ${months.length} months.';
    }
    final parts = [
      for (final month in months)
        '${LocalDates.format(month.month, 'MMMM')}: '
            '${month.completed} of ${month.total} finished',
    ];
    return 'Completion trend. ${parts.join('. ')}.';
  }
}
