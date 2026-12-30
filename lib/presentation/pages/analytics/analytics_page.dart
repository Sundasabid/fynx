import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../core/utils/analytics_aggregator.dart';
import '../../../domain/repositories/transaction_repository.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/transaction/transaction_range_cubit.dart';
import '../export/export_page.dart';
import 'widgets/category_breakdown_chart.dart';
import 'widgets/monthly_trends_chart.dart';
import 'widgets/peak_spending_indicator.dart';
import 'widgets/spending_comparison.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';
import '../../../config/themes/theme_surfaces.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';

/// How many months the trends chart shows.
const int _trendMonths = 6;

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Scoped to this screen: analytics asks for a wide, user-picked range
    // that no other screen wants to keep in memory (audit C1, M15).
    return BlocProvider<TransactionRangeCubit>(
      create: (_) => TransactionRangeCubit(
        repository: context.read<TransactionRepository>(),
      ),
      child: const _AnalyticsView(),
    );
  }
}

class _AnalyticsView extends StatefulWidget {
  const _AnalyticsView();

  @override
  State<_AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends State<_AnalyticsView> {
  late DateTime _rangeStart;
  late DateTime _rangeEnd;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _rangeStart = DateTime(now.year, now.month, 1);
    _rangeEnd = DateTime(now.year, now.month + 1, 0);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// The window the three aggregates together need: the picked range, the
  /// equally long period before it (for the comparison card) and the last
  /// [_trendMonths] months (for the trends chart) — nothing beyond that.
  void _load() {
    final now = DateTime.now();
    final previousStart = _rangeStart
        .subtract(const Duration(days: 1))
        .subtract(_rangeEnd.difference(_rangeStart));
    final trendStart = DateTime(now.year, now.month - (_trendMonths - 1), 1);

    context.read<TransactionRangeCubit>().load(
      from: previousStart.isBefore(trendStart) ? previousStart : trendStart,
      to: _rangeEnd.isAfter(now) ? _rangeEnd : now,
    );
  }

  Future<void> _pickRange(BuildContext context) async {
    final theme = Theme.of(context);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _rangeStart, end: _rangeEnd),
      builder: (context, child) => Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(primary: AppColors.neon),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _rangeStart = picked.start;
      _rangeEnd = picked.end;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rangeState = context.watch<TransactionRangeCubit>().state;
    final categoryState = context.watch<CategoryBloc>().state;

    final loaded = rangeState.transactions;
    final inRange = AnalyticsAggregator.filterByRange(
      loaded,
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
              context.push(Routes.export, extra: ExportDataset.analytics);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: rangeState.isLoading && loaded.isEmpty
            ? const AppLoadingView(label: 'Loading analytics')
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                children: [
                  _RangeSelector(
                    start: _rangeStart,
                    end: _rangeEnd,
                    onTap: () => _pickRange(context),
                  ),
                  if (rangeState.errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _RangeError(
                      message: rangeState.errorMessage!,
                      onRetry: _load,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  SpendingComparison(
                    comparison: AnalyticsAggregator.periodComparison(
                      loaded,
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
                    months: AnalyticsAggregator.monthlyTrends(
                      loaded,
                      months: _trendMonths,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// A short, friendly message with a Retry — never exception text (audit H2).
class _RangeError extends StatelessWidget {
  const _RangeError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _RangeSelector extends StatelessWidget {
  final DateTime start;
  final DateTime end;
  final VoidCallback onTap;

  const _RangeSelector({
    required this.start,
    required this.end,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatter = DateFormat('MMM d, yyyy');

    return Semantics(
      container: true,
      button: true,
      label:
          'Date range, ${formatter.format(start)} to ${formatter.format(end)}',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: theme.panelSurface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: AppIconSize.sm,
                  color: AppColors.neon,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    '${formatter.format(start)} — ${formatter.format(end)}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: AppIconSize.sm,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
