import '../../domain/entities/transaction.dart';

/// Sums over a list of transactions the screen already holds.
///
/// Every figure is in minor units (paise) and every sum is an `int`, so a
/// month of entries adds up to the same number however many there are. The
/// two functions that return a ratio — [getSavingsRate] and the
/// percent-change pair — are the exceptions, and they say so in their names.
///
/// These fold a list in Dart, which is only correct because the list is the
/// page the screen is already showing. Totals over everything the user has
/// ever recorded come from `TransactionRepository.getTotalsBetween`, which
/// the backend computes.

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool _isInMonth(DateTime dt, DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final next = DateTime(month.year, month.month + 1, 1);
  return !dt.isBefore(first) && dt.isBefore(next);
}

int monthTotalSpendMinor({
  required DateTime month,
  required List<TransactionEntity> transactions,
}) {
  var total = 0;
  for (final tx in transactions) {
    if (tx.isIncome) continue;
    if (!_isInMonth(tx.dateTime, month)) continue;
    total += tx.amountMinor;
  }
  return total;
}

int allTimeTotalSpendMinor({required List<TransactionEntity> transactions}) {
  var total = 0;
  for (final tx in transactions) {
    if (tx.isIncome) continue;
    total += tx.amountMinor;
  }
  return total;
}

int monthTotalIncomeMinor({
  required DateTime month,
  required List<TransactionEntity> transactions,
}) {
  var total = 0;
  for (final tx in transactions) {
    if (!tx.isIncome) continue;
    if (!_isInMonth(tx.dateTime, month)) continue;
    total += tx.amountMinor;
  }
  return total;
}

int allTimeTotalIncomeMinor({required List<TransactionEntity> transactions}) {
  var total = 0;
  for (final tx in transactions) {
    if (!tx.isIncome) continue;
    total += tx.amountMinor;
  }
  return total;
}

Map<DateTime, int> dailySpendForMonthMinor({
  required DateTime month,
  required List<TransactionEntity> transactions,
}) {
  final out = <DateTime, int>{};
  for (final tx in transactions) {
    if (tx.isIncome) continue;
    if (!_isInMonth(tx.dateTime, month)) continue;

    final key = _dateOnly(tx.dateTime);
    out[key] = (out[key] ?? 0) + tx.amountMinor;
  }
  return out;
}

/// A percentage, not an amount: 0 when there is no previous month to
/// compare against.
double percentChangeMonthToMonthSpend({
  required DateTime currentMonth,
  required List<TransactionEntity> transactions,
}) {
  final prevMonth = DateTime(currentMonth.year, currentMonth.month - 1, 1);
  final current = monthTotalSpendMinor(
    month: currentMonth,
    transactions: transactions,
  );
  final previous = monthTotalSpendMinor(
    month: prevMonth,
    transactions: transactions,
  );

  if (previous <= 0) return 0;
  return ((current - previous) / previous) * 100.0;
}

double percentChangeMonthToMonthIncome({
  required DateTime currentMonth,
  required List<TransactionEntity> transactions,
}) {
  final prevMonth = DateTime(currentMonth.year, currentMonth.month - 1, 1);
  final current = monthTotalIncomeMinor(
    month: currentMonth,
    transactions: transactions,
  );
  final previous = monthTotalIncomeMinor(
    month: prevMonth,
    transactions: transactions,
  );

  if (previous <= 0) return 0;
  return ((current - previous) / previous) * 100.0;
}

/// What share of income was kept, as a percentage from -100 to 100.
double getSavingsRate({required int incomeMinor, required int expenseMinor}) {
  if (incomeMinor <= 0) return 0;
  final rate = ((incomeMinor - expenseMinor) / incomeMinor) * 100;
  return rate.clamp(-100.0, 100.0);
}

Map<String, int> getTopSpendingCategoriesMinor({
  required List<TransactionEntity> transactions,
  int limit = 5,
}) {
  final categories = <String, int>{};
  for (final tx in transactions) {
    if (tx.isIncome) continue;
    categories[tx.category] =
        (categories[tx.category] ?? 0) + tx.amountMinor;
  }

  final sortedEntries = categories.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final result = <String, int>{};
  for (var i = 0; i < sortedEntries.length && i < limit; i++) {
    result[sortedEntries[i].key] = sortedEntries[i].value;
  }
  return result;
}

/// Daily net cash flow for the last [days] days, in minor units.
Map<DateTime, int> getDailyNetCashFlowMinor({
  required List<TransactionEntity> transactions,
  int days = 7,
}) {
  final flow = <DateTime, int>{};
  final now = _dateOnly(DateTime.now());

  for (var i = 0; i < days; i++) {
    flow[now.subtract(Duration(days: i))] = 0;
  }

  for (final tx in transactions) {
    final txDate = _dateOnly(tx.dateTime);
    if (flow.containsKey(txDate)) {
      flow[txDate] = tx.isIncome
          ? (flow[txDate] ?? 0) + tx.amountMinor
          : (flow[txDate] ?? 0) - tx.amountMinor;
    }
  }
  return flow;
}
