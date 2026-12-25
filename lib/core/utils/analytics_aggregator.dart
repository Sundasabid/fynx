import '../../domain/entities/transaction.dart';

/// Total expense for one category within a period, in minor units (paise).
class CategoryTotal {
  final String category;
  final int totalMinor;

  const CategoryTotal({required this.category, required this.totalMinor});
}

/// Income vs. expense totals for one calendar month, in minor units.
class MonthlyTotal {
  /// First day of the month this total covers.
  final DateTime month;
  final int incomeMinor;
  final int expenseMinor;

  const MonthlyTotal({
    required this.month,
    required this.incomeMinor,
    required this.expenseMinor,
  });
}

/// This-period vs. previous-period expense comparison, in minor units.
class PeriodComparison {
  final int currentMinor;
  final int previousMinor;

  const PeriodComparison({
    required this.currentMinor,
    required this.previousMinor,
  });

  /// Percent change vs. the previous period. Null when there's no previous
  /// spend to compare against (avoids a divide-by-zero / infinite jump).
  double? get deltaPercent => previousMinor == 0
      ? null
      : ((currentMinor - previousMinor) / previousMinor) * 100;
}

/// Average expense for one day of the week, using [DateTime.weekday]
/// (1 = Monday ... 7 = Sunday).
///
/// The average is truncated to whole minor units. A fraction of a paisa is
/// below the resolution of anything the user can be shown.
class WeekdayAverage {
  final int weekday;
  final int averageMinor;

  const WeekdayAverage({required this.weekday, required this.averageMinor});
}

/// Pure, UI-agnostic aggregation over an already-loaded transaction list —
/// every screen (Dashboard, History, Analytics) already has this list via
/// `TransactionBloc`, so these are plain functions over data already in
/// memory rather than a new repository/query layer.
class AnalyticsAggregator {
  AnalyticsAggregator._();

  static List<TransactionEntity> filterByRange(
    List<TransactionEntity> transactions,
    DateTime start,
    DateTime end,
  ) {
    // Inclusive of the whole end day, not just midnight.
    final endInclusive = DateTime(end.year, end.month, end.day, 23, 59, 59);
    return transactions
        .where(
          (t) =>
              !t.dateTime.isBefore(start) && !t.dateTime.isAfter(endInclusive),
        )
        .toList();
  }

  /// Expense-only totals per category, sorted highest first.
  static List<CategoryTotal> categoryBreakdown(
    List<TransactionEntity> transactions,
  ) {
    final totals = <String, int>{};
    for (final t in transactions.where((t) => !t.isIncome)) {
      totals[t.category] = (totals[t.category] ?? 0) + t.amountMinor;
    }
    final result = totals.entries
        .map((e) => CategoryTotal(category: e.key, totalMinor: e.value))
        .toList();
    result.sort((a, b) => b.totalMinor.compareTo(a.totalMinor));
    return result;
  }

  /// Income/expense totals for the last [months] calendar months (oldest
  /// first), including months with no transactions at all as zero rows so a
  /// bar chart's x-axis stays evenly spaced.
  static List<MonthlyTotal> monthlyTrends(
    List<TransactionEntity> transactions, {
    int months = 6,
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final buckets = <DateTime, MonthlyTotal>{};

    for (int i = months - 1; i >= 0; i--) {
      final m = DateTime(reference.year, reference.month - i, 1);
      buckets[m] = MonthlyTotal(month: m, incomeMinor: 0, expenseMinor: 0);
    }

    for (final t in transactions) {
      final key = DateTime(t.dateTime.year, t.dateTime.month, 1);
      final existing = buckets[key];
      if (existing == null) continue; // outside the requested window
      buckets[key] = MonthlyTotal(
        month: key,
        incomeMinor: existing.incomeMinor + (t.isIncome ? t.amountMinor : 0),
        expenseMinor:
            existing.expenseMinor + (!t.isIncome ? t.amountMinor : 0),
      );
    }

    final ordered = buckets.values.toList()
      ..sort((a, b) => a.month.compareTo(b.month));
    return ordered;
  }

  /// Total expense in [start]..[end] vs. the immediately preceding period of
  /// the same length (e.g. this month vs. last month, or this week vs. last
  /// week — whatever range the caller passes in).
  static PeriodComparison periodComparison(
    List<TransactionEntity> transactions,
    DateTime start,
    DateTime end,
  ) {
    final periodLength = end.difference(start);
    final previousEnd = start.subtract(const Duration(days: 1));
    final previousStart = previousEnd.subtract(periodLength);

    int sumExpenseMinor(List<TransactionEntity> txs) => txs
        .where((t) => !t.isIncome)
        .fold(0, (total, t) => total + t.amountMinor);

    final current = sumExpenseMinor(filterByRange(transactions, start, end));
    final previous = sumExpenseMinor(
      filterByRange(transactions, previousStart, previousEnd),
    );
    return PeriodComparison(currentMinor: current, previousMinor: previous);
  }

  /// Average expense per weekday, plus which weekday has the highest
  /// average — the "peak spending day" callout.
  static List<WeekdayAverage> weekdayAverages(
    List<TransactionEntity> transactions,
  ) {
    final totals = List<int>.filled(8, 0); // index 1..7
    final counts = List<int>.filled(8, 0);

    for (final t in transactions.where((t) => !t.isIncome)) {
      totals[t.dateTime.weekday] += t.amountMinor;
      counts[t.dateTime.weekday] += 1;
    }

    return [
      for (int weekday = 1; weekday <= 7; weekday++)
        WeekdayAverage(
          weekday: weekday,
          averageMinor: counts[weekday] == 0
              ? 0
              : totals[weekday] ~/ counts[weekday],
        ),
    ];
  }

  /// The single weekday with the highest average expense, or null when
  /// there's no expense data at all to judge from.
  static WeekdayAverage? peakSpendingDay(List<TransactionEntity> transactions) {
    final averages = weekdayAverages(transactions);
    if (averages.every((a) => a.averageMinor == 0)) return null;
    return averages.reduce((a, b) => b.averageMinor > a.averageMinor ? b : a);
  }
}
