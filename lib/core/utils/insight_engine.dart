import 'dart:isolate';

import '../../domain/entities/transaction.dart';
import '../../domain/entities/insight.dart';
import 'dashboard_aggregations.dart';
import 'package:penny/core/money/money.dart';

class InsightEngine {
  final List<TransactionEntity> transactions;
  final DateTime currentMonth;

  /// The symbol of the currency the account keeps its money in.
  ///
  /// These sentences are read by the person about their own money, and they
  /// used to say `PKR` whatever currency Settings had been set to (audit
  /// H18). Passed in rather than read here: this is pure Dart and part of it
  /// runs on another isolate, so it cannot reach a bloc.
  final String currencySymbol;

  InsightEngine({
    required this.transactions,
    required this.currentMonth,
    required this.currencySymbol,
  });

  /// [amountMinor] in the account's currency.
  String _money(int amountMinor, {bool showDecimals = true}) => Money.format(
    amountMinor,
    symbol: currencySymbol,
    showDecimals: showDecimals,
  );

  /// The same insights, worked out on another isolate (audit M8).
  ///
  /// Measured against a full 200-transaction window — the most the repository
  /// will return — [generateInsights] takes about 110 ms in the Dart VM and
  /// roughly 20 ms with nothing to read at all, because the cost is in the
  /// thirty-odd passes rather than in any one of them. Even divided by the
  /// speed-up an AOT release build gives, that is several dropped frames, and
  /// the bloc runs it again after every transaction the user adds.
  ///
  /// Spawning an isolate costs a millisecond or two and copying the window
  /// costs a little more, which is why this is the one aggregation in the app
  /// that gets one: `CreditScoreCalculator` over the same data measures about
  /// 4 ms in the VM, where the hop would cost more than the work.
  static Future<List<InsightEntity>> generateOffThread({
    required List<TransactionEntity> transactions,
    required DateTime currentMonth,
    required String currencySymbol,
  }) {
    // Nothing to send and nothing to do. Worth the check: an isolate for an
    // empty list is pure overhead, and this is the state a new account is in.
    if (transactions.isEmpty) {
      return Future.value(const <InsightEntity>[]);
    }

    return Isolate.run(
      () => InsightEngine(
        transactions: transactions,
        currentMonth: currentMonth,
        currencySymbol: currencySymbol,
      ).generateInsights(),
    );
  }

  List<InsightEntity> generateInsights() {
    if (transactions.isEmpty) return [];

    final List<InsightEntity> insights = [];

    // 0. WELCOME / SYSTEM CHECK
    insights.add(
      InsightEntity(
        id: 'system_ready',
        title: 'Fynx is Analysis Ready',
        description:
            'I\'ve analyzed your ${transactions.length} historical transactions to find patterns for you.',
        type: InsightType.tip,
        impact: InsightImpact.neutral,
        priority: InsightPriority.low,
        createdAt: DateTime.now(),
      ),
    );

    // 1. SUMMARY
    insights.addAll(_calculateSummaryInsight());

    // 1.5 PROJECTIONS (New)
    final projection = _calculateProjections();
    if (projection != null) insights.add(projection);

    // Determine the month to analyze
    final analysisMonth = _getEffectiveAnalysisMonth();

    // 2. Velocity Insight
    final velocityInsight = _calculateVelocity();
    if (velocityInsight != null) insights.add(velocityInsight);

    // 3. Anomaly Insights
    insights.addAll(_detectAnomalies(analysisMonth));

    // 4. Trend Insights
    insights.addAll(_calculateTrends(analysisMonth));

    // 5. GLOBAL / ALL-TIME Insights
    insights.addAll(_calculateGlobalInsights());

    // 6. RUNWAY & MILESTONES (New)
    final runway = _calculateRunway();
    if (runway != null) insights.add(runway);

    insights.addAll(_checkMilestones());
    insights.addAll(_detectLargeExpenses(analysisMonth));

    return insights;
  }

  InsightEntity? _calculateProjections() {
    final now = DateTime.now();
    final spendThisMonthMinor = monthTotalSpendMinor(
      month: currentMonth,
      transactions: transactions,
    );
    if (spendThisMonthMinor <= 0 || now.month != currentMonth.month) {
      return null;
    }

    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final elapsedDays = now.day;

    if (elapsedDays < 5) {
      return null; // Wait for at least 5 days for data sanity
    }

    final projectedTotalMinor =
        (spendThisMonthMinor ~/ elapsedDays) * daysInMonth;
    final avgMonthlySpendMinor = _getAverageMonthlySpendMinor(lastMonths: 3);

    if (avgMonthlySpendMinor > 0) {
      final diffMinor = projectedTotalMinor - avgMonthlySpendMinor;
      // Worth telling the user about once the gap passes 1,000 major units.
      if (diffMinor > 1000 * Money.minorUnitsPerMajor) {
        return InsightEntity(
          id: 'projection_high',
          title: 'Month-End Projection',
          description:
              'At your current pace, you\'ll spend '
              '${_money(projectedTotalMinor)} by month-end, which '
              'is ${_money(diffMinor)} above your average.',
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
    }
    return null;
  }

  List<InsightEntity> _calculateSummaryInsight() {
    final analysisMonth = _getEffectiveAnalysisMonth();
    final monthTxs = transactions
        .where((t) => _inLocalMonth(t.dateTime, analysisMonth))
        .toList();

    if (monthTxs.isEmpty) return [];

    final totalOutMinor = monthTxs
        .where((t) => !t.isIncome)
        .fold(0, (total, t) => total + t.amountMinor);
    final totalInMinor = monthTxs
        .where((t) => t.isIncome)
        .fold(0, (total, t) => total + t.amountMinor);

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

  DateTime _getEffectiveAnalysisMonth() {
    final now = DateTime.now();
    final hasCurrentData = transactions.any(
      (t) => _inLocalMonth(t.dateTime, now),
    );

    if (hasCurrentData) return DateTime(now.year, now.month, 1);
    if (transactions.isEmpty) return currentMonth;

    final latestTx = transactions.reduce(
      (a, b) => a.dateTime.isAfter(b.dateTime) ? a : b,
    );
    final latestLocal = latestTx.dateTime.toLocal();
    return DateTime(latestLocal.year, latestLocal.month, 1);
  }

  InsightEntity? _calculateVelocity() {
    final now = DateTime.now();
    if (currentMonth.month != now.month || currentMonth.year != now.year) {
      return null;
    }

    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final elapsedDays = now.day;
    final timeRatio = elapsedDays / daysInMonth;

    final totalSpendMinor = monthTotalSpendMinor(
      month: currentMonth,
      transactions: transactions,
    );
    final avgSpendMinor = _getAverageMonthlySpendMinor(lastMonths: 3);

    if (avgSpendMinor <= 0 || totalSpendMinor <= 0) return null;
    final spendRatio = totalSpendMinor / avgSpendMinor;

    if (spendRatio > timeRatio + 0.1) {
      return InsightEntity(
        id: 'velocity_${currentMonth.month}',
        title: 'Spending Velocity Alert',
        description:
            'You\'ve used ${(spendRatio * 100).toStringAsFixed(0)}% of your typical budget in only ${(timeRatio * 100).toStringAsFixed(0)}% of the month.',
        type: InsightType.velocity,
        impact: InsightImpact.warning,
        priority: InsightPriority.high, // Alerts!
        actionType: InsightActionType.setBudget,
        createdAt: DateTime.now(),
        metadata: {'spend_ratio': spendRatio, 'time_ratio': timeRatio},
      );
    }
    return null;
  }

  List<InsightEntity> _detectAnomalies(DateTime targetMonth) {
    final List<InsightEntity> anomalies = [];
    final monthTxs = transactions
        .where((t) => !t.isIncome && _inLocalMonth(t.dateTime, targetMonth))
        .toList();

    final catHistory = <String, List<int>>{};
    for (final tx in transactions) {
      if (tx.isIncome) continue;
      catHistory.putIfAbsent(tx.category, () => []).add(tx.amountMinor);
    }

    for (final tx in monthTxs) {
      final history = catHistory[tx.category] ?? [];
      if (history.length < 2) continue;
      final avgMinor = history.reduce((a, b) => a + b) ~/ history.length;

      // 30% above the category's own average, compared without leaving
      // whole minor units: 13/10 rather than 1.3.
      if (tx.amountMinor > (avgMinor * 13) ~/ 10) {
        anomalies.add(
          InsightEntity(
            id: 'anomaly_${tx.id}',
            title: 'Spending Anomaly Detected',
            description:
                'Your payment at ${tx.merchant} is significantly higher than your typical ${tx.category} spending.',
            type: InsightType.anomaly,
            impact: InsightImpact.warning,
            priority: InsightPriority.high, // Alerts!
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
    }
    anomalies.sort(
      (a, b) => (b.metadata['amount_minor'] as int).compareTo(
        a.metadata['amount_minor'] as int,
      ),
    );
    return anomalies.take(3).toList();
  }

  List<InsightEntity> _calculateTrends(DateTime targetMonth) {
    final List<InsightEntity> trends = [];
    final prevMonth = DateTime(targetMonth.year, targetMonth.month - 1, 1);

    final currentCatTotals = getTopSpendingCategoriesMinor(
      transactions: transactions
          .where((t) => _inLocalMonth(t.dateTime, targetMonth) && !t.isIncome)
          .toList(),
      limit: 10,
    );
    final prevCatTotals = getTopSpendingCategoriesMinor(
      transactions: transactions
          .where((t) => _inLocalMonth(t.dateTime, prevMonth) && !t.isIncome)
          .toList(),
      limit: 10,
    );

    for (final entry in currentCatTotals.entries) {
      final cat = entry.key;
      final currentAmountMinor = entry.value;
      final prevAmountMinor = prevCatTotals[cat] ?? 0;

      if (prevAmountMinor > 0) {
        final growth =
            ((currentAmountMinor - prevAmountMinor) / prevAmountMinor) * 100;
        if (growth > 15) {
          trends.add(
            InsightEntity(
              id: 'trend_$cat',
              title: '$cat spend is rising',
              description:
                  'Your $cat expenses have grown by ${growth.round()}% compared to last month.',
              type: InsightType.trend,
              impact: InsightImpact.neutral,
              priority: InsightPriority.medium,
              actionType: InsightActionType.setBudget,
              category: cat,
              createdAt: DateTime.now(),
              metadata: {'growth': growth, 'amount_minor': currentAmountMinor},
            ),
          );
        }
      }
    }
    return trends;
  }

  List<InsightEntity> _calculateGlobalInsights() {
    final List<InsightEntity> globals = [];
    final expenses = transactions.where((t) => !t.isIncome).toList();
    final income = transactions.where((t) => t.isIncome).toList();

    if (expenses.isNotEmpty && income.isNotEmpty) {
      final totalOutMinor = expenses.fold(
        0,
        (total, t) => total + t.amountMinor,
      );
      final totalInMinor = income.fold(0, (total, t) => total + t.amountMinor);
      final savingsRate = totalInMinor > 0
          ? ((totalInMinor - totalOutMinor) / totalInMinor * 100).clamp(
              0.0,
              100.0,
            )
          : 0.0;

      globals.add(
        InsightEntity(
          id: 'global_savings_rate',
          title: 'Lifetime Savings Rate',
          description:
              'You\'ve saved ${savingsRate.toStringAsFixed(1)}% of all income tracked in Fynx.',
          type: InsightType.tip,
          impact: InsightImpact.positive,
          priority: InsightPriority.low,
          createdAt: DateTime.now(),
          metadata: {'rate': savingsRate},
        ),
      );
    }
    return globals;
  }

  /// Mean spend over the last [lastMonths] months that had any, in minor
  /// units. Months with nothing recorded are left out rather than counted
  /// as zero, so one quiet month does not halve the average.
  int _getAverageMonthlySpendMinor({int lastMonths = 3}) {
    var total = 0;
    var count = 0;
    final now = DateTime.now();
    for (var i = 1; i <= lastMonths; i++) {
      final targetMonth = DateTime(now.year, now.month - i, 1);
      final spendMinor = monthTotalSpendMinor(
        month: targetMonth,
        transactions: transactions,
      );
      if (spendMinor > 0) {
        total += spendMinor;
        count++;
      }
    }
    return count > 0 ? total ~/ count : 0;
  }

  InsightEntity? _calculateRunway() {
    final expenses = transactions.where((t) => !t.isIncome).toList();
    final income = transactions.where((t) => t.isIncome).toList();
    if (expenses.isEmpty || income.isEmpty) return null;

    final totalOutMinor = expenses.fold(0, (total, t) => total + t.amountMinor);
    final totalInMinor = income.fold(0, (total, t) => total + t.amountMinor);
    final balanceMinor = totalInMinor - totalOutMinor;

    if (balanceMinor <= 0) return null;

    // Calculate daily average spend from last 30 days
    final now = DateTime.now();
    final thirtyDaysAgo = now.subtract(const Duration(days: 30));
    final recentExpenses = expenses
        .where((t) => t.dateTime.isAfter(thirtyDaysAgo))
        .toList();

    if (recentExpenses.isEmpty) return null;

    final recentTotalMinor = recentExpenses.fold(
      0,
      (total, t) => total + t.amountMinor,
    );
    final dailyAvgMinor = recentTotalMinor ~/ 30;

    if (dailyAvgMinor <= 0) return null;

    final daysRemaining = balanceMinor ~/ dailyAvgMinor;
    final runoutDate = now.add(Duration(days: daysRemaining));

    if (daysRemaining < 60) {
      // Only show if runway is less than 2 months
      return InsightEntity(
        id: 'runway_prediction',
        title: 'Financial Runway Alert',
        description:
            'At your current spending rate of '
            '${_money(dailyAvgMinor)}/day, your funds will last '
            'until ${runoutDate.day} ${_monthName(runoutDate)}'
            '${now.year != runoutDate.year ? " ${runoutDate.year}" : ""}.',
        type: InsightType.projection,
        impact: daysRemaining < 15
            ? InsightImpact.warning
            : InsightImpact.neutral,
        priority: daysRemaining < 15
            ? InsightPriority.high
            : InsightPriority.medium,
        createdAt: DateTime.now(),
        metadata: {'days': daysRemaining, 'date': runoutDate.toIso8601String()},
      );
    }
    return null;
  }

  List<InsightEntity> _checkMilestones() {
    final List<InsightEntity> milestones = [];
    final expenses = transactions.where((t) => !t.isIncome).toList();
    final income = transactions.where((t) => t.isIncome).toList();

    final totalOutMinor = expenses.fold(0, (total, t) => total + t.amountMinor);
    final totalInMinor = income.fold(0, (total, t) => total + t.amountMinor);
    final balanceMinor = totalInMinor - totalOutMinor;

    // Savings milestones, in minor units: 5k, 10k, 25k, 50k, 100k.
    const targetsMinor = [
      5000 * Money.minorUnitsPerMajor,
      10000 * Money.minorUnitsPerMajor,
      25000 * Money.minorUnitsPerMajor,
      50000 * Money.minorUnitsPerMajor,
      100000 * Money.minorUnitsPerMajor,
    ];
    const windowMinor = 5000 * Money.minorUnitsPerMajor;

    for (final targetMinor in targetsMinor) {
      if (balanceMinor >= targetMinor &&
          balanceMinor < targetMinor + windowMinor) {
        // Show when just reached
        milestones.add(
          InsightEntity(
            id: 'milestone_${targetMinor ~/ Money.minorUnitsPerMajor}',
            title: 'Savings Milestone Reached!',
            description:
                'Congratulations! You\'ve officially saved over '
                '${_money(targetMinor, showDecimals: false)}. '
                'You\'re building a solid financial future.',
            type: InsightType.tip,
            impact: InsightImpact.positive,
            priority: InsightPriority.high,
            createdAt: DateTime.now(),
            metadata: {'target_minor': targetMinor},
          ),
        );
      }
    }
    return milestones;
  }

  List<InsightEntity> _detectLargeExpenses(DateTime targetMonth) {
    final List<InsightEntity> large = [];
    final monthTxs = transactions
        .where((t) => !t.isIncome && _inLocalMonth(t.dateTime, targetMonth))
        .toList();

    final avgMonthlySpendMinor = _getAverageMonthlySpendMinor(lastMonths: 3);
    if (avgMonthlySpendMinor <= 0) return [];

    for (final tx in monthTxs) {
      if (tx.amountMinor > avgMonthlySpendMinor ~/ 4) {
        // Single expense > 25% of avg monthly
        large.add(
          InsightEntity(
            id: 'large_expense_${tx.id}',
            title: 'Significant Single Expense',
            description:
                'Your payment of ${_money(tx.amountMinor)} at '
                '${tx.merchant} represents a large portion of your typical '
                'monthly spending.',
            type: InsightType.anomaly,
            impact: InsightImpact.neutral,
            priority: InsightPriority.medium,
            createdAt: DateTime.now(),
            category: tx.category,
            metadata: {'amount_minor': tx.amountMinor, 'merchant': tx.merchant},
          ),
        );
      }
    }
    return large;
  }

  String _monthName(DateTime date) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return m[date.month - 1];
  }
}

/// Whether [when] falls in [month] on the person's own calendar.
///
/// Entities hold their timestamps in UTC, so reading `.month` straight off
/// one gives the UTC month: east of UTC a transaction entered in the first
/// hours of the 1st is stored as the last day of the month before, and every
/// monthly figure here used to count it in that earlier month
/// (CLAUDE.md §5). [month] is already a local marker, built by a screen with
/// `DateTime(year, month, 1)`.
bool _inLocalMonth(DateTime when, DateTime month) {
  final local = when.toLocal();
  return local.month == month.month && local.year == month.year;
}
