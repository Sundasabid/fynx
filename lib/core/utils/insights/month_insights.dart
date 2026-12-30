part of '../insight_engine.dart';

/// The insights about the month being analysed.
extension _MonthInsights on InsightEngine {
  /// "At your current pace you will spend X by month end."
  ///
  /// Only when the projection is meaningfully above the recent average. That
  /// used to mean "more than 1,000 major units above", a flat figure which in
  /// rupees is a rounding error and in dollars is a month's rent: the gap is
  /// measured against the average itself now, so it reads the same in any
  /// currency (audit H18, H33).
  InsightEntity? _calculateProjections() {
    final now = DateTime.now();
    final spendThisMonthMinor = monthTotalSpendMinor(
      month: currentMonth,
      transactions: transactions,
    );
    if (spendThisMonthMinor <= 0 || now.month != currentMonth.month) {
      return null;
    }

    // Fewer than five days in and the pace says more about one shopping trip
    // than about the month.
    final elapsedDays = now.day;
    if (elapsedDays < 5) return null;

    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final projectedTotalMinor =
        (spendThisMonthMinor ~/ elapsedDays) * daysInMonth;
    final avgMonthlySpendMinor = _getAverageMonthlySpendMinor();
    if (avgMonthlySpendMinor <= 0) return null;

    final diffMinor = projectedTotalMinor - avgMonthlySpendMinor;
    if (diffMinor <= avgMonthlySpendMinor ~/ 10) return null;

    return InsightEntity(
      id: 'projection_high',
      title: 'Month-End Projection',
      description:
          'At your current pace, you will spend '
          '${_money(projectedTotalMinor)} by month-end, which is '
          '${_money(diffMinor)} above your average.',
      type: InsightType.projection,
      impact: InsightImpact.warning,
      priority: InsightPriority.medium,
      createdAt: DateTime.now(),
      metadata: {
        'projected_minor': projectedTotalMinor,
        'diff_minor': diffMinor,
      },
    );
  }

  /// What the month holds, in one line.
  List<InsightEntity> _calculateSummaryInsight() {
    final analysisMonth = _getEffectiveAnalysisMonth();
    final monthTxs = transactions
        .where((t) => _inLocalMonth(t.dateTime, analysisMonth))
        .toList();

    if (monthTxs.isEmpty) return const [];

    var totalOutMinor = 0;
    var totalInMinor = 0;
    for (final tx in monthTxs) {
      if (tx.isIncome) {
        totalInMinor += tx.amountMinor;
      } else {
        totalOutMinor += tx.amountMinor;
      }
    }

    return [
      InsightEntity(
        id: 'summary_overview',
        title: 'Activity Overview',
        description:
            'In ${_monthName(analysisMonth)}, you tracked '
            '${_money(totalOutMinor)} in expenses and '
            '${_money(totalInMinor)} in income.',
        type: InsightType.tip,
        impact: InsightImpact.positive,
        priority: InsightPriority.low,
        createdAt: DateTime.now(),
        metadata: {
          'total_out_minor': totalOutMinor,
          'total_in_minor': totalInMinor,
        },
      ),
    ];
  }

  /// Spending faster through the month than the month is passing.
  InsightEntity? _calculateVelocity() {
    final now = DateTime.now();
    if (currentMonth.month != now.month || currentMonth.year != now.year) {
      return null;
    }

    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final timeRatio = now.day / daysInMonth;

    final totalSpendMinor = monthTotalSpendMinor(
      month: currentMonth,
      transactions: transactions,
    );
    final avgSpendMinor = _getAverageMonthlySpendMinor();
    if (avgSpendMinor <= 0 || totalSpendMinor <= 0) return null;

    final spendRatio = totalSpendMinor / avgSpendMinor;
    if (spendRatio <= timeRatio + 0.1) return null;

    return InsightEntity(
      id: 'velocity_${currentMonth.month}',
      title: 'Spending Velocity Alert',
      description:
          'You have used ${(spendRatio * 100).toStringAsFixed(0)}% of your '
          'typical budget in only ${(timeRatio * 100).toStringAsFixed(0)}% '
          'of the month.',
      type: InsightType.velocity,
      impact: InsightImpact.warning,
      priority: InsightPriority.high,
      actionType: InsightActionType.setBudget,
      createdAt: DateTime.now(),
      metadata: {'spend_ratio': spendRatio, 'time_ratio': timeRatio},
    );
  }

  /// Payments well above what that category usually costs.
  List<InsightEntity> _detectAnomalies(DateTime targetMonth) {
    final catHistory = <String, List<int>>{};
    for (final tx in transactions) {
      if (tx.isIncome) continue;
      catHistory.putIfAbsent(tx.category, () => []).add(tx.amountMinor);
    }

    final anomalies = <InsightEntity>[];
    for (final tx in transactions) {
      if (tx.isIncome || !_inLocalMonth(tx.dateTime, targetMonth)) continue;

      final history = catHistory[tx.category] ?? const [];
      if (history.length < 2) continue;
      final avgMinor = history.reduce((a, b) => a + b) ~/ history.length;

      // 30% above the category's own average, compared without leaving
      // whole minor units: 13/10 rather than 1.3.
      if (tx.amountMinor <= (avgMinor * 13) ~/ 10) continue;

      anomalies.add(
        InsightEntity(
          id: 'anomaly_${tx.id}',
          title: 'Spending Anomaly Detected',
          description:
              'Your payment at ${tx.merchant} is significantly higher than '
              'your typical ${tx.category} spending.',
          type: InsightType.anomaly,
          impact: InsightImpact.warning,
          priority: InsightPriority.high,
          actionType: InsightActionType.viewHistory,
          category: tx.category,
          createdAt: DateTime.now(),
          metadata: {
            'amount_minor': tx.amountMinor,
            'average_minor': avgMinor,
            'merchant': tx.merchant,
          },
        ),
      );
    }

    return _largestFirst(anomalies);
  }

  /// Categories costing noticeably more than they did last month.
  List<InsightEntity> _calculateTrends(DateTime targetMonth) {
    final prevMonth = DateTime(targetMonth.year, targetMonth.month - 1, 1);

    final monthExpenses = [
      for (final tx in transactions)
        if (!tx.isIncome && _inLocalMonth(tx.dateTime, targetMonth)) tx,
    ];
    if (monthExpenses.isEmpty) return const [];

    final monthTotalMinor = monthExpenses.fold(
      0,
      (total, tx) => total + tx.amountMinor,
    );

    final currentCatTotals = getTopSpendingCategoriesMinor(
      transactions: monthExpenses,
      limit: 10,
    );
    final prevCatTotals = getTopSpendingCategoriesMinor(
      transactions: [
        for (final tx in transactions)
          if (!tx.isIncome && _inLocalMonth(tx.dateTime, prevMonth)) tx,
      ],
      limit: 10,
    );

    final trends = <InsightEntity>[];
    for (final entry in currentCatTotals.entries) {
      final currentAmountMinor = entry.value;
      final prevAmountMinor = prevCatTotals[entry.key] ?? 0;
      if (prevAmountMinor <= 0) continue;

      // A category that is a twentieth of the month is not worth a headline
      // whatever its percentage: 150 rupees of stationery against 100 last
      // month is "up 50%", and telling someone that is noise (audit H33).
      if (currentAmountMinor * 20 < monthTotalMinor) continue;

      final growth =
          ((currentAmountMinor - prevAmountMinor) / prevAmountMinor) * 100;
      if (growth <= 15) continue;

      trends.add(
        InsightEntity(
          id: 'trend_${entry.key}',
          title: '${entry.key} spend is rising',
          description:
              'Your ${entry.key} expenses have grown by '
              '${growth.round()}% compared to last month.',
          type: InsightType.trend,
          impact: InsightImpact.neutral,
          priority: InsightPriority.medium,
          actionType: InsightActionType.setBudget,
          category: entry.key,
          createdAt: DateTime.now(),
          metadata: {'growth': growth, 'amount_minor': currentAmountMinor},
        ),
      );
    }
    return trends;
  }

  /// Single payments that take a real bite out of a typical month.
  List<InsightEntity> _detectLargeExpenses(DateTime targetMonth) {
    final avgMonthlySpendMinor = _getAverageMonthlySpendMinor();
    if (avgMonthlySpendMinor <= 0) return const [];

    final large = <InsightEntity>[];
    for (final tx in transactions) {
      if (tx.isIncome || !_inLocalMonth(tx.dateTime, targetMonth)) continue;
      if (tx.amountMinor <= avgMonthlySpendMinor ~/ 4) continue;

      large.add(
        InsightEntity(
          id: 'large_expense_${tx.id}',
          title: 'Significant Single Expense',
          description:
              'Your payment of ${_money(tx.amountMinor)} at ${tx.merchant} '
              'represents a large portion of your typical monthly spending.',
          type: InsightType.anomaly,
          impact: InsightImpact.neutral,
          priority: InsightPriority.medium,
          createdAt: DateTime.now(),
          category: tx.category,
          metadata: {'amount_minor': tx.amountMinor, 'merchant': tx.merchant},
        ),
      );
    }

    // Capped like the anomalies above it. Someone with three months of rent
    // in the window used to get one of these for every payment, which buries
    // every other insight in the feed (audit H33).
    return _largestFirst(large);
  }

  /// The biggest three, by the amount each is about.
  List<InsightEntity> _largestFirst(List<InsightEntity> insights) {
    insights.sort(
      (a, b) => (b.metadata['amount_minor'] as int).compareTo(
        a.metadata['amount_minor'] as int,
      ),
    );
    return insights.take(3).toList();
  }
}
