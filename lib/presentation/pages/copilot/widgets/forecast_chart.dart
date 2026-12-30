// Audit reference: AUDIT_REPORT.md — H32 (a chart whose grey line and its own
// badge stated two different month-end figures), M9 (340-line file) and H8.

import 'package:flutter/material.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../domain/entities/spend_forecast.dart';
import '../../../widgets/account_currency.dart';
import 'forecast_chart_parts.dart';
import 'forecast_line_chart.dart';

/// This month's spending, and the line that carries it to month end.
class ForecastChart extends StatelessWidget {
  const ForecastChart({
    required this.actualDailySpendMinor,
    required this.projectedMonthEndMinor,
    super.key,
  });

  /// One entry per elapsed day, in minor units (paise). See [Money].
  final List<int> actualDailySpendMinor;

  /// In minor units (paise).
  final int projectedMonthEndMinor;

  @override
  Widget build(BuildContext context) {
    final forecast = SpendForecast.from(
      dailySpendMinor: actualDailySpendMinor,
      projectedMonthEndMinor: projectedMonthEndMinor,
    );

    if (!forecast.hasEnoughData) return const ForecastEmpty();

    final estimate = forecast.projectedMonthEndMinor > 0
        ? context.money(forecast.projectedMonthEndMinor)
        : null;

    return ForecastCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ForecastHeader(estimate: estimate),
          const SizedBox(height: AppSpacing.md),
          const ForecastLegend(),
          const SizedBox(height: 32),
          // A line chart says nothing at all to a screen reader, so the
          // figures it draws are spoken instead (CLAUDE.md §11).
          Semantics(
            label: _spoken(context, forecast),
            excludeSemantics: true,
            child: ForecastLineChart(forecast: forecast),
          ),
          const SizedBox(height: AppSpacing.xxl),
          ForecastNote(text: _note(context, forecast, estimate)),
        ],
      ),
    );
  }

  /// What the chart would tell someone who can see it.
  String _spoken(BuildContext context, SpendForecast forecast) {
    final days = forecast.cumulativeMinor.length;
    final spent = context.money(forecast.spentSoFarMinor);
    final buffer = StringBuffer(
      'Spending forecast. $spent over $days '
      '${days == 1 ? 'day' : 'days'} so far this month.',
    );

    if (forecast.projectedMonthEndMinor > forecast.spentSoFarMinor) {
      buffer.write(
        ' On track for ${context.money(forecast.projectedMonthEndMinor)} '
        'by day ${forecast.daysInMonth}.',
      );
    }
    return buffer.toString();
  }

  /// The sentence under the chart.
  ///
  /// It used to promise a figure that was not there whenever the
  /// co-pilot had no projection to give, because it tested the wrong figure:
  /// spend so far, not the projection itself (audit H32).
  String _note(BuildContext context, SpendForecast forecast, String? estimate) {
    if (estimate == null) {
      return 'Fynx needs a few more transactions to build a reliable '
          'spending forecast.';
    }
    return 'Based on your recent habits, you are on track to spend '
        '~$estimate by the end of this month.';
  }
}
