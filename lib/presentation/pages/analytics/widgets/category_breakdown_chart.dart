import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/analytics_aggregator.dart';
import '../../../../domain/entities/category.dart';
import 'package:penny/core/money/money.dart';

/// Expense-by-category pie chart. Segment colors come from each category's
/// own `colorHex` (the same source of truth `balance_page.dart` already
/// uses), so this matches the color a category shows everywhere else in
/// the app instead of inventing a separate chart palette.
class CategoryBreakdownChart extends StatefulWidget {
  final List<CategoryTotal> breakdown;
  final List<CategoryEntity> categories;

  const CategoryBreakdownChart({
    super.key,
    required this.breakdown,
    required this.categories,
  });

  @override
  State<CategoryBreakdownChart> createState() => _CategoryBreakdownChartState();
}

class _CategoryBreakdownChartState extends State<CategoryBreakdownChart> {
  int? _touchedIndex;

  Color _colorFor(String category) {
    final match = widget.categories
        .where((c) => c.name.toLowerCase() == category.toLowerCase())
        .toList();
    if (match.isEmpty) return AppColors.textOnLightMuted;
    try {
      return Color(
        int.parse(match.first.colorHex.replaceFirst('0x', ''), radix: 16),
      );
    } catch (_) {
      return AppColors.textOnLightMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final totalMinor = widget.breakdown.fold<int>(
      0,
      (total, c) => total + c.totalMinor,
    );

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.donut_large_rounded,
                color: AppColors.neon,
                size: AppIconSize.dense,
              ),
              const SizedBox(width: AppSpacing.sm),
              const Text(
                'SPENDING BY CATEGORY',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: AppColors.neon,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (widget.breakdown.isEmpty)
            _emptyState(theme)
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 36,
                      pieTouchData: PieTouchData(
                        touchCallback: (event, response) {
                          setState(() {
                            _touchedIndex =
                                response?.touchedSection?.touchedSectionIndex;
                          });
                        },
                      ),
                      sections: [
                        for (int i = 0; i < widget.breakdown.length; i++)
                          PieChartSectionData(
                            value: widget.breakdown[i].totalMinor.asMajorDouble,
                            color: _colorFor(widget.breakdown[i].category),
                            radius: _touchedIndex == i ? 34 : 28,
                            showTitle: false,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xl),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in widget.breakdown.take(6))
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _colorFor(entry.category),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  entry.category,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              Text(
                                totalMinor == 0
                                    ? '0%'
                                    : '${(entry.totalMinor / totalMinor * 100).round()}%',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      child: Center(
        child: Text(
          'No expenses in this period yet.',
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
  }
}
