// Audit reference: AUDIT_REPORT.md — H33 (four statements about someone's
// money worked out from a 90-day window and told to them as lifetime fact)
// and M9 (564-line file).

import 'dart:isolate';

import 'package:penny/core/money/money.dart';

import '../../domain/entities/insight.dart';
import '../../domain/entities/transaction.dart';
import 'dashboard_aggregations.dart';

part 'insights/month_insights.dart';
part 'insights/window_insights.dart';

/// Reads a window of transactions and writes the sentences the Insights
/// screen shows.
///
/// Pure Dart, and part of it runs on another isolate, so it cannot reach a
/// bloc: everything it needs is passed in.
class InsightEngine {
  InsightEngine({
    required this.transactions,
    required this.currentMonth,
    required this.currencySymbol,
    required this.windowDays,
  });

  final List<TransactionEntity> transactions;
  final DateTime currentMonth;

  /// The symbol of the currency the account keeps its money in.
  ///
  /// These sentences are read by the person about their own money, and they
  /// used to say `PKR` whatever currency Settings had been set to (audit
  /// H18).
  final String currencySymbol;

  /// How far back [transactions] reaches.
  ///
  /// The engine is handed a bounded recent window, never the whole history
  /// (audit C1). It used to say so nowhere, and three of its insights read
  /// as lifetime claims: a "Lifetime Savings Rate", a run-out date for
  /// "your funds", and "you've officially saved over 50,000" — all of them
  /// income minus expenses over ninety days, which is not what anyone has
  /// saved and not what anyone holds (audit H33). Every sentence that rests
  /// on the window now says which window it is.
  final int windowDays;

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
    required int windowDays,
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
        windowDays: windowDays,
      ).generateInsights(),
    );
  }

  List<InsightEntity> generateInsights() {
    if (transactions.isEmpty) return const [];

    final analysisMonth = _getEffectiveAnalysisMonth();

    return [
      _readyNotice(),
      ..._calculateSummaryInsight(),
      ?_calculateProjections(),
      ?_calculateVelocity(),
      ..._detectAnomalies(analysisMonth),
      ..._calculateTrends(analysisMonth),
      ..._calculateSavingsRate(),
      ?_calculateRunway(),
      ..._checkMilestones(),
      ..._detectLargeExpenses(analysisMonth),
    ];
  }

  /// "I have read your last ninety days."
  ///
  /// It used to say "I've analyzed your N historical transactions", where N
  /// was the count in the window: someone with two years of records was told
  /// the app had read all of it (audit H33, same fault as H17).
  InsightEntity _readyNotice() {
    final count = transactions.length;

    return InsightEntity(
      id: 'system_ready',
      title: 'Fynx is Analysis Ready',
      description:
          'I have looked at the $count '
          '${count == 1 ? 'transaction' : 'transactions'} in $_windowPhrase '
          'to find patterns for you.',
      type: InsightType.tip,
      impact: InsightImpact.neutral,
      priority: InsightPriority.low,
      createdAt: DateTime.now(),
    );
  }

  /// "the last 90 days", for the sentences that rest on the window.
  String get _windowPhrase => 'your last $windowDays days';

  /// The month the insights are about: this one if anything has been
  /// recorded in it, otherwise the month of the latest record.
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

  String _monthName(DateTime date) {
    const months = [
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
    return months[date.month - 1];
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
