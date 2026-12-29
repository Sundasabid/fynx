import '../../../core/utils/dashboard_aggregations.dart';
import '../../../domain/entities/transaction.dart';

/// Every number the balance screen shows, worked out once.
///
/// Out of `build()` on purpose: eight figures were being derived inside it,
/// including two loops over the transaction list, so each of the three nested
/// BlocBuilders re-ran the arithmetic on any change to any of the three blocs
/// (CLAUDE.md §1, "keep build() methods pure and cheap"). Plain Dart, so the
/// sums can be tested without a widget.
class BalanceFigures {
  const BalanceFigures({
    required this.windowed,
    required this.incomeMinor,
    required this.expenseMinor,
    required this.balanceMinor,
    required this.lockedInVaultsMinor,
    required this.safeToSpendMinor,
    required this.savingsRate,
    required this.topCategoriesMinor,
    required this.dailyFlowMinor,
  });

  /// Works the figures out for the window the user has chosen.
  ///
  /// [monthOnly] limits the totals to [now]'s own month; the weekly cash flow
  /// is always the last seven days, because that is what the chart says it
  /// is.
  factory BalanceFigures.from({
    required List<TransactionEntity> all,
    required bool monthOnly,
    required DateTime now,
    required int lockedInVaultsMinor,
  }) {
    final windowed = monthOnly
        ? all
              .where(
                (t) =>
                    t.dateTime.month == now.month &&
                    t.dateTime.year == now.year,
              )
              .toList(growable: false)
        : all;

    var incomeMinor = 0;
    var expenseMinor = 0;
    for (final transaction in windowed) {
      if (transaction.isIncome) {
        incomeMinor += transaction.amountMinor;
      } else {
        expenseMinor += transaction.amountMinor;
      }
    }

    final balanceMinor = incomeMinor - expenseMinor;

    return BalanceFigures(
      windowed: windowed,
      incomeMinor: incomeMinor,
      expenseMinor: expenseMinor,
      balanceMinor: balanceMinor,
      lockedInVaultsMinor: lockedInVaultsMinor,
      // What is left once the vaults have their share. It can go negative,
      // and it is shown that way: a vault the user has over-committed to is
      // something they need to know about.
      safeToSpendMinor: balanceMinor - lockedInVaultsMinor,
      savingsRate: getSavingsRate(
        incomeMinor: incomeMinor,
        expenseMinor: expenseMinor,
      ),
      topCategoriesMinor: getTopSpendingCategoriesMinor(transactions: windowed),
      dailyFlowMinor: getDailyNetCashFlowMinor(transactions: all, days: 7),
    );
  }

  /// The transactions inside the chosen window.
  final List<TransactionEntity> windowed;

  final int incomeMinor;
  final int expenseMinor;
  final int balanceMinor;
  final int lockedInVaultsMinor;
  final int safeToSpendMinor;
  final double savingsRate;
  final Map<String, int> topCategoriesMinor;
  final Map<DateTime, int> dailyFlowMinor;

  /// The single largest expense in the window, or null if there was none.
  TransactionEntity? get largestExpense {
    TransactionEntity? largest;
    for (final transaction in windowed) {
      if (transaction.isIncome) continue;
      if (largest == null || transaction.amountMinor > largest.amountMinor) {
        largest = transaction;
      }
    }
    return largest;
  }
}
