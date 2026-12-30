// Every entity holds its timestamp in UTC. These sums are the person's own
// calendar — "this month", "the last seven days" — so they have to be read
// in local time. Reading `.year/.month/.day` off a UTC DateTime filed a
// transaction entered at 2 a.m. in Pakistan under the evening before, and one
// entered on the 1st under the month before.
//
// The assertions are written as invariants against LocalDates rather than
// against fixed dates, so they hold whatever time zone the test machine is
// in and still fail on a machine east or west of UTC if the conversion is
// dropped again.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/money/money.dart';
import 'package:penny/core/utils/dashboard_aggregations.dart';
import 'package:penny/core/utils/local_dates.dart';
import 'package:penny/domain/entities/transaction.dart';

TransactionEntity expense(DateTime when, num amount, {String id = 'e'}) =>
    TransactionEntity.manualExpense(
      id: id,
      merchant: 'Imtiaz',
      category: 'Groceries',
      amountMinor: Money.fromMajor(amount),
      dateTime: when,
      paymentMethod: 'Cash',
    );

TransactionEntity income(DateTime when, num amount, {String id = 'i'}) =>
    TransactionEntity.manualIncome(
      id: id,
      merchant: 'Employer',
      category: 'Salary',
      amountMinor: Money.fromMajor(amount),
      dateTime: when,
      paymentMethod: 'Bank',
    );

void main() {
  group('daily spend for a month', () {
    test('is keyed by the day the person spent it', () {
      // Half past midnight, where the person is. Stored as the evening
      // before once it is east of UTC.
      final local = DateTime(2026, 12, 15, 0, 30);
      final stored = local.toUtc();
      final month = DateTime(2026, 12, 1);

      final daily = dailySpendForMonthMinor(
        month: month,
        transactions: [expense(stored, 1250.50)],
      );

      expect(daily.keys.single, LocalDates.startOfLocalDay(stored));
      expect(daily.values.single, 125050);
    });

    test('two entries on the same local day land in one bucket', () {
      final morning = DateTime(2026, 12, 15, 9).toUtc();
      final night = DateTime(2026, 12, 15, 23, 45).toUtc();

      final daily = dailySpendForMonthMinor(
        month: DateTime(2026, 12, 1),
        transactions: [
          expense(morning, 100, id: 'a'),
          expense(night, 50, id: 'b'),
        ],
      );

      expect(daily, hasLength(1));
      expect(daily.values.single, Money.fromMajor(150));
    });

    test('and ones either side of local midnight do not', () {
      final before = DateTime(2026, 12, 15, 23, 59).toUtc();
      final after = DateTime(2026, 12, 16, 0, 1).toUtc();

      final daily = dailySpendForMonthMinor(
        month: DateTime(2026, 12, 1),
        transactions: [
          expense(before, 100, id: 'a'),
          expense(after, 50, id: 'b'),
        ],
      );

      expect(daily, hasLength(2));
    });
  });

  group('a month total', () {
    test('counts the first hours of the 1st as this month', () {
      // The case the old code got wrong: local 1 Dec 00:30 is stored as
      // 30 Nov in UTC+5, and the December total left it out.
      final stored = DateTime(2026, 12, 1, 0, 30).toUtc();

      expect(
        monthTotalSpendMinor(
          month: DateTime(2026, 12, 1),
          transactions: [expense(stored, 500)],
        ),
        Money.fromMajor(500),
      );
    });

    test('and the last hours of the month as this month, not the next', () {
      final stored = DateTime(2026, 12, 31, 23, 30).toUtc();

      expect(
        monthTotalSpendMinor(
          month: DateTime(2026, 12, 1),
          transactions: [expense(stored, 500)],
        ),
        Money.fromMajor(500),
      );
      expect(
        monthTotalSpendMinor(
          month: DateTime(2027, 1, 1),
          transactions: [expense(stored, 500)],
        ),
        0,
      );
    });

    test('income and expense are kept apart', () {
      final when = DateTime(2026, 12, 10, 12).toUtc();
      final rows = [expense(when, 300, id: 'a'), income(when, 1000, id: 'b')];

      expect(
        monthTotalSpendMinor(month: DateTime(2026, 12, 1), transactions: rows),
        Money.fromMajor(300),
      );
      expect(
        monthTotalIncomeMinor(month: DateTime(2026, 12, 1), transactions: rows),
        Money.fromMajor(1000),
      );
    });

    test('a month with nothing in it is zero, not a crash', () {
      expect(
        monthTotalSpendMinor(
          month: DateTime(2026, 11, 1),
          transactions: const [],
        ),
        0,
      );
    });
  });

  group('daily net cash flow', () {
    test('opens a bucket for each of the last seven local days', () {
      final flow = getDailyNetCashFlowMinor(transactions: const []);

      expect(flow, hasLength(7));
      expect(flow.values.every((v) => v == 0), isTrue);
      expect(flow.keys, contains(LocalDates.startOfLocalDay(DateTime.now())));
      // Every key is a local midnight, so a transaction's own local day can
      // match one. Built from calendar fields rather than by subtracting a
      // Duration, which lands an hour off where the clocks change.
      expect(flow.keys.every((k) => k.hour == 0 && k.minute == 0), isTrue);
    });

    test('today\'s spending lands on today, not yesterday', () {
      final now = DateTime.now();
      // Early this morning, local. Stored as yesterday evening east of UTC.
      final stored = DateTime(now.year, now.month, now.day, 1).toUtc();

      final flow = getDailyNetCashFlowMinor(
        transactions: [expense(stored, 200)],
      );

      expect(flow[LocalDates.startOfLocalDay(now)], Money.fromMajor(-200));
    });

    test('income adds and expense subtracts', () {
      final now = DateTime.now();
      final noon = DateTime(now.year, now.month, now.day, 12).toUtc();

      final flow = getDailyNetCashFlowMinor(
        transactions: [
          income(noon, 1000, id: 'a'),
          expense(noon, 250, id: 'b'),
        ],
      );

      expect(flow[LocalDates.startOfLocalDay(now)], Money.fromMajor(750));
    });

    test('anything older than the window is left out', () {
      final old = DateTime.now().subtract(const Duration(days: 30)).toUtc();

      final flow = getDailyNetCashFlowMinor(transactions: [expense(old, 999)]);

      expect(flow.values.every((v) => v == 0), isTrue);
    });
  });

  group('top categories', () {
    test('are ordered by what was spent and cut to the limit', () {
      final when = DateTime(2026, 12, 10, 12).toUtc();

      final top = getTopSpendingCategoriesMinor(
        transactions: [
          expense(when, 100, id: 'a'),
          TransactionEntity.manualExpense(
            id: 'b',
            merchant: 'Shell',
            category: 'Fuel',
            amountMinor: Money.fromMajor(900),
            dateTime: when,
            paymentMethod: 'Card',
          ),
          income(when, 5000, id: 'c'),
        ],
        limit: 1,
      );

      // Income is not spending.
      expect(top, {'Fuel': Money.fromMajor(900)});
    });
  });

  group('the savings rate', () {
    test('is zero when nothing came in, not infinity', () {
      expect(getSavingsRate(incomeMinor: 0, expenseMinor: 5000), 0);
    });

    test('cannot read past -100 when spending outran income', () {
      expect(
        getSavingsRate(
          incomeMinor: Money.fromMajor(100),
          expenseMinor: Money.fromMajor(10000),
        ),
        -100.0,
      );
    });
  });
}
