import '../../domain/entities/transaction.dart';
import 'local_dates.dart';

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

/// A transaction's day *where the person is*.
///
/// Every entity holds its timestamp in UTC, so reading `.year/.month/.day`
/// straight off one gives the UTC calendar: in Pakistan (UTC+5) a
/// transaction entered at 2 a.m. is stored as 9 p.m. the day before, and
/// every figure below used to file it under that earlier day — and, on the
/// 1st of a month, under the earlier *month* (CLAUDE.md §5).
DateTime _localDay(DateTime d) => LocalDates.startOfLocalDay(d);

/// Whether [dt] falls in [month], both read as the person's own calendar.
///
/// [month] is already a local marker — screens build it with
/// `DateTime(year, month, 1)` — so only [dt] has to be converted.
bool _isInMonth(DateTime dt, DateTime month) {
  final local = dt.toLocal();
  final first = DateTime(month.year, month.month, 1);
  final next = DateTime(month.year, month.month + 1, 1);
  return !local.isBefore(first) && local.isBefore(next);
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

    final key = _localDay(tx.dateTime);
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
    categories[tx.category] = (categories[tx.category] ?? 0) + tx.amountMinor;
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
  final today = _localDay(DateTime.now());

  for (var i = 0; i < days; i++) {
    // Built from the calendar fields, not by subtracting a Duration: a day
    // is 23 or 25 hours where the clocks change, and `subtract` would land
    // the key an hour either side of midnight and never match a bucket.
    flow[DateTime(today.year, today.month, today.day - i)] = 0;
  }

  for (final tx in transactions) {
    final txDate = _localDay(tx.dateTime);
    if (flow.containsKey(txDate)) {
      flow[txDate] = tx.isIncome
          ? (flow[txDate] ?? 0) + tx.amountMinor
          : (flow[txDate] ?? 0) - tx.amountMinor;
    }
  }
  return flow;
}
