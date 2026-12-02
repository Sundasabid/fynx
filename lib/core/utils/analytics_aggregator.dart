import '../../domain/entities/transaction.dart';

/// Total expense for one category within a period.
class CategoryTotal {
  final String category;
  final double total;

  const CategoryTotal({required this.category, required this.total});
}

/// Income vs. expense totals for one calendar month.
class MonthlyTotal {
  /// First day of the month this total covers.
  final DateTime month;
  final double income;
  final double expense;

  const MonthlyTotal({
    required this.month,
    required this.income,
    required this.expense,
  });
}

/// This-period vs. previous-period expense comparison.
class PeriodComparison {
  final double current;
  final double previous;

  const PeriodComparison({required this.current, required this.previous});

  /// Percent change vs. the previous period. Null when there's no previous
  /// spend to compare against (avoids a divide-by-zero / infinite jump).
  double? get deltaPercent =>
      previous == 0 ? null : ((current - previous) / previous) * 100;
}

/// Average expense for one day of the week, using [DateTime.weekday]
/// (1 = Monday ... 7 = Sunday).
class WeekdayAverage {
  final int weekday;
  final double average;

  const WeekdayAverage({required this.weekday, required this.average});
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
    final totals = <String, double>{};
    for (final t in transactions.where((t) => !t.isIncome)) {
      totals[t.category] = (totals[t.category] ?? 0) + t.amount;
    }
    final result = totals.entries
        .map((e) => CategoryTotal(category: e.key, total: e.value))
        .toList();
    result.sort((a, b) => b.total.compareTo(a.total));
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
      buckets[m] = MonthlyTotal(month: m, income: 0, expense: 0);
    }

    for (final t in transactions) {
      final key = DateTime(t.dateTime.year, t.dateTime.month, 1);
      final existing = buckets[key];
      if (existing == null) continue; // outside the requested window
      buckets[key] = MonthlyTotal(
        month: key,
        income: existing.income + (t.isIncome ? t.amount : 0),
        expense: existing.expense + (!t.isIncome ? t.amount : 0),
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

    double sumExpense(List<TransactionEntity> txs) =>
        txs.where((t) => !t.isIncome).fold(0.0, (sum, t) => sum + t.amount);

    final current = sumExpense(filterByRange(transactions, start, end));
    final previous = sumExpense(
      filterByRange(transactions, previousStart, previousEnd),
    );
    return PeriodComparison(current: current, previous: previous);
  }

  /// Average expense per weekday, plus which weekday has the highest
  /// average — the "peak spending day" callout.
  static List<WeekdayAverage> weekdayAverages(
    List<TransactionEntity> transactions,
  ) {
    final totals = List<double>.filled(8, 0); // index 1..7
    final counts = List<int>.filled(8, 0);

    for (final t in transactions.where((t) => !t.isIncome)) {
      totals[t.dateTime.weekday] += t.amount;
      counts[t.dateTime.weekday] += 1;
    }

    return [
      for (int weekday = 1; weekday <= 7; weekday++)
        WeekdayAverage(
          weekday: weekday,
          average: counts[weekday] == 0 ? 0 : totals[weekday] / counts[weekday],
        ),
    ];
  }

  /// The single weekday with the highest average expense, or null when
  /// there's no expense data at all to judge from.
  static WeekdayAverage? peakSpendingDay(List<TransactionEntity> transactions) {
    final averages = weekdayAverages(transactions);
    if (averages.every((a) => a.average == 0)) return null;
    return averages.reduce((a, b) => b.average > a.average ? b : a);
  }
}
