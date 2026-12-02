import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../core/utils/analytics_aggregator.dart';
import '../../../core/widgets/paywall/premium_gate.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import '../export/export_page.dart';
import 'widgets/category_breakdown_chart.dart';
import 'widgets/monthly_trends_chart.dart';
import 'widgets/peak_spending_indicator.dart';
import 'widgets/spending_comparison.dart';

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  late DateTime _rangeStart;
  late DateTime _rangeEnd;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _rangeStart = DateTime(now.year, now.month, 1);
    _rangeEnd = DateTime(now.year, now.month + 1, 0);
  }

  Future<void> _pickRange(BuildContext context) async {
    final theme = Theme.of(context);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _rangeStart, end: _rangeEnd),
      builder: (context, child) => Theme(
        data: theme.copyWith(colorScheme: theme.colorScheme.copyWith(primary: AppColors.neon)),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _rangeStart = picked.start;
        _rangeEnd = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final transactionState = context.watch<TransactionBloc>().state;
    final categoryState = context.watch<CategoryBloc>().state;

    final inRange = AnalyticsAggregator.filterByRange(
      transactionState.transactions,
      _rangeStart,
      _rangeEnd,
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Analytics'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Export',
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PremiumGate(
                    featureName: 'Export',
                    child: ExportPage(initialDataset: ExportDataset.analytics),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: transactionState.isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.neon))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  _RangeSelector(
                    start: _rangeStart,
                    end: _rangeEnd,
                    onTap: () => _pickRange(context),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SpendingComparison(
                    comparison: AnalyticsAggregator.periodComparison(
                      transactionState.transactions,
                      _rangeStart,
                      _rangeEnd,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PeakSpendingIndicator(
                    peak: AnalyticsAggregator.peakSpendingDay(inRange),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  CategoryBreakdownChart(
                    breakdown: AnalyticsAggregator.categoryBreakdown(inRange),
                    categories: categoryState.categories,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  MonthlyTrendsChart(
                    months: AnalyticsAggregator.monthlyTrends(transactionState.transactions),
                  ),
                ],
              ),
      ),
    );
  }
}

class _RangeSelector extends StatelessWidget {
  final DateTime start;
  final DateTime end;
  final VoidCallback onTap;

  const _RangeSelector({required this.start, required this.end, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formatter = DateFormat('MMM d, yyyy');

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface2 : AppColors.lightSurface2,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded, size: AppIconSize.sm, color: AppColors.neon),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                '${formatter.format(start)} — ${formatter.format(end)}',
                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, size: AppIconSize.sm),
          ],
        ),
      ),
    );
  }
}
