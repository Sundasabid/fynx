// Audit reference: AUDIT_REPORT.md — H33. The engine is handed a bounded
// ninety-day window and used to tell the person lifetime facts from it: a
// "Lifetime Savings Rate", a run-out date for "your funds", and "you have
// officially saved over 50,000" — all of them income minus expenses over
// ninety days, which is neither what anyone has saved nor what anyone holds.
//
// These are the engine's first tests (audit H8).
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/utils/insight_engine.dart';
import 'package:penny/domain/entities/insight.dart';
import 'package:penny/domain/entities/transaction.dart';

void main() {
  final now = DateTime.now();

  TransactionEntity tx({
    required int amountMinor,
    String id = 't1',
    String merchant = 'Shop',
    String category = 'Food',
    bool isIncome = false,
    int daysAgo = 1,
  }) => TransactionEntity(
    id: id,
    merchant: merchant,
    category: category,
    amountMinor: amountMinor,
    dateTime: now.subtract(Duration(days: daysAgo)),
    paymentMethod: 'Cash',
    source: TransactionSource.manual,
    isIncome: isIncome,
  );

  List<InsightEntity> insightsFor(
    List<TransactionEntity> transactions, {
    int windowDays = 90,
  }) => InsightEngine(
    transactions: transactions,
    currentMonth: DateTime(now.year, now.month, 1),
    currencySymbol: r'$',
    windowDays: windowDays,
  ).generateInsights();

  InsightEntity? find(List<InsightEntity> insights, String id) {
    for (final insight in insights) {
      if (insight.id == id) return insight;
    }
    return null;
  }

  group('what it says it read', () {
    test('names the window instead of calling it the whole history', () {
      final insights = insightsFor([
        tx(amountMinor: 1000),
        tx(id: 't2', amountMinor: 2000),
      ]);

      final ready = find(insights, 'system_ready')!;
      expect(ready.description, contains('your last 90 days'));
      expect(ready.description, isNot(contains('historical')));
    });

    test('an empty window produces nothing at all', () {
      expect(insightsFor(const []), isEmpty);
    });
  });

  group('the savings rate', () {
    test('is about the window, and is not called lifetime', () {
      final insights = insightsFor([
        tx(amountMinor: 100000, isIncome: true),
        tx(id: 't2', amountMinor: 25000),
      ]);

      final rate = find(insights, 'window_savings_rate')!;
      expect(rate.title, 'Savings Rate');
      expect(rate.description, contains('75.0%'));
      expect(rate.description, contains('over your last 90 days'));
      expect(rate.metadata['window_days'], 90);
      expect(find(insights, 'global_savings_rate'), isNull);
    });

    test('is left out when nothing came in', () {
      final insights = insightsFor([tx(amountMinor: 25000)]);

      expect(find(insights, 'window_savings_rate'), isNull);
    });
  });

  group('the runway', () {
    test('states the surplus rather than claiming to know what is held', () {
      final insights = insightsFor([
        tx(amountMinor: 200000, isIncome: true, daysAgo: 20),
        for (var day = 1; day <= 20; day++)
          tx(id: 'e$day', amountMinor: 8000, daysAgo: day),
      ]);

      final runway = find(insights, 'runway_prediction')!;
      expect(runway.title, 'Spending Runway');
      expect(runway.description, contains('more coming in than going out'));
      expect(runway.description, isNot(contains('your funds')));
      expect(runway.metadata['surplus_minor'], 200000 - 20 * 8000);
    });

    test('divides the daily rate by the days the records cover', () {
      // Five days of records at 100.00 a day. Dividing by a flat thirty
      // would read as 16.66 a day and stretch the runway six times too far.
      final insights = insightsFor([
        tx(amountMinor: 500000, isIncome: true, daysAgo: 5),
        for (var day = 1; day <= 5; day++)
          tx(id: 'e$day', amountMinor: 10000, daysAgo: day),
      ]);

      final runway = find(insights, 'runway_prediction')!;
      expect(runway.description, contains(r'$100.00 a day'));
      expect(runway.description, isNot(contains(r'$16.66')));
      // 450,000 of surplus at 10,000 a day.
      expect(runway.metadata['days'], 45);
    });

    test('is left out when the window is in deficit', () {
      final insights = insightsFor([
        tx(amountMinor: 10000, isIncome: true),
        tx(id: 't2', amountMinor: 90000),
      ]);

      expect(find(insights, 'runway_prediction'), isNull);
    });
  });

  group('the milestone', () {
    test('is worded as being ahead over the window, not as savings held', () {
      final insights = insightsFor([
        tx(amountMinor: 3000000, isIncome: true, daysAgo: 2),
        tx(id: 't2', amountMinor: 200000, daysAgo: 1),
      ]);

      final milestone = insights.where((i) => i.id.startsWith('milestone_'));
      expect(milestone, hasLength(1));
      expect(milestone.single.title, startsWith('You are ahead by'));
      expect(milestone.single.description, contains('your last 90 days'));
      expect(milestone.single.description, isNot(contains('officially saved')));
    });
  });

  group('noise in the feed', () {
    test('caps significant single expenses at three', () {
      final insights = insightsFor([
        // Three months of history so there is an average to measure against.
        for (var month = 1; month <= 3; month++)
          tx(id: 'h$month', amountMinor: 400000, daysAgo: 30 * month),
        // Six rent-sized payments this month.
        for (var i = 1; i <= 6; i++)
          tx(id: 'r$i', amountMinor: 300000 + i, merchant: 'Rent $i'),
      ]);

      final large = insights.where((i) => i.id.startsWith('large_expense_'));
      expect(large, hasLength(3));
      // The biggest three, in order.
      expect(large.first.metadata['amount_minor'], 300006);
    });

    test('caps anomalies at three', () {
      final insights = insightsFor([
        for (var i = 1; i <= 8; i++)
          tx(id: 'a$i', amountMinor: i <= 2 ? 1000 : 50000 + i),
      ]);

      expect(insights.where((i) => i.id.startsWith('anomaly_')), hasLength(3));
    });

    test('leaves out a category that is a twentieth of the month', () {
      final insights = insightsFor([
        // This month: a lot of rent, a little stationery.
        tx(id: 'rent', amountMinor: 5000000, category: 'Bills'),
        tx(id: 'pen', amountMinor: 15000, category: 'Stationery'),
        // Last month: half as much stationery, so it has "grown 100%".
        tx(
          id: 'pen_prev',
          amountMinor: 7500,
          category: 'Stationery',
          daysAgo: 35,
        ),
      ]);

      expect(find(insights, 'trend_Stationery'), isNull);
    });
  });

  group('the month-end projection', () {
    test('needs the gap to be a real share of the average, not a flat sum', () {
      // Three past months at 100,000 major units, this month on the same
      // pace. A flat "1,000 above average" threshold fired on noise.
      final transactions = <TransactionEntity>[
        for (var month = 1; month <= 3; month++)
          tx(
            id: 'h$month',
            amountMinor: 10000000,
            daysAgo: 30 * month + now.day,
          ),
      ];

      final onPace = insightsFor([
        ...transactions,
        for (var day = 1; day <= now.day; day++)
          tx(id: 'd$day', amountMinor: 10000000 ~/ 31, daysAgo: now.day - day),
      ]);

      final projection = find(onPace, 'projection_high');
      if (projection != null) {
        // If it fired at all, the gap it reports must be more than a tenth
        // of the average rather than a flat figure.
        expect(
          projection.metadata['diff_minor'] as int,
          greaterThan(10000000 ~/ 10),
        );
      }
    });
  });
}
