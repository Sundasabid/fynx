import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/money/money.dart';
import 'package:penny/core/utils/analytics_aggregator.dart';
import 'package:penny/domain/entities/transaction.dart';

TransactionEntity expense({
  required String id,
  required String category,
  required num amount,
  required DateTime dateTime,
  String merchant = 'Test Merchant',
}) {
  return TransactionEntity.manualExpense(
    id: id,
    merchant: merchant,
    category: category,
    amountMinor: Money.fromMajor(amount),
    dateTime: dateTime,
    paymentMethod: 'Cash',
  );
}

TransactionEntity income({
  required String id,
  required num amount,
  required DateTime dateTime,
  String category = 'Salary',
}) {
  return TransactionEntity.manualIncome(
    id: id,
    merchant: 'Employer',
    category: category,
    amountMinor: Money.fromMajor(amount),
    dateTime: dateTime,
    paymentMethod: 'Bank',
  );
}

void main() {
  group('filterByRange', () {
    test(
      'includes transactions on the boundary dates, excludes outside them',
      () {
        final txs = [
          expense(
            id: '1',
            category: 'Food',
            amount: 100,
            dateTime: DateTime(2026, 3, 1, 9),
          ),
          expense(
            id: '2',
            category: 'Food',
            amount: 200,
            dateTime: DateTime(2026, 3, 15),
          ),
          expense(
            id: '3',
            category: 'Food',
            amount: 300,
            dateTime: DateTime(2026, 3, 31, 23, 30),
          ),
          expense(
            id: '4',
            category: 'Food',
            amount: 400,
            dateTime: DateTime(2026, 4, 1),
          ),
          expense(
            id: '5',
            category: 'Food',
            amount: 500,
            dateTime: DateTime(2026, 2, 28),
          ),
        ];

        final result = AnalyticsAggregator.filterByRange(
          txs,
          DateTime(2026, 3, 1),
          DateTime(2026, 3, 31),
        );

        expect(result.map((t) => t.id), containsAll(['1', '2', '3']));
        expect(result.map((t) => t.id), isNot(contains('4')));
        expect(result.map((t) => t.id), isNot(contains('5')));
      },
    );
  });

  group('categoryBreakdown', () {
    test('sums expenses per category, ignores income, sorts highest first', () {
      final txs = [
        expense(
          id: '1',
          category: 'Food',
          amount: 500,
          dateTime: DateTime(2026, 3, 1),
        ),
        expense(
          id: '2',
          category: 'Food',
          amount: 300,
          dateTime: DateTime(2026, 3, 2),
        ),
        expense(
          id: '3',
          category: 'Transport',
          amount: 1000,
          dateTime: DateTime(2026, 3, 3),
        ),
        income(id: '4', amount: 50000, dateTime: DateTime(2026, 3, 4)),
      ];

      final result = AnalyticsAggregator.categoryBreakdown(txs);

      expect(result.length, 2);
      expect(result[0].category, 'Transport');
      expect(result[0].totalMinor, Money.fromMajor(1000));
      expect(result[1].category, 'Food');
      expect(result[1].totalMinor, Money.fromMajor(800));
    });

    test('returns an empty list for no expense data', () {
      expect(AnalyticsAggregator.categoryBreakdown([]), isEmpty);
    });
  });

  group('monthlyTrends', () {
    test(
      'includes months with zero transactions as zero rows, oldest first',
      () {
        final now = DateTime(2026, 3, 15);
        final txs = [
          expense(
            id: '1',
            category: 'Food',
            amount: 100,
            dateTime: DateTime(2026, 3, 5),
          ),
          income(id: '2', amount: 5000, dateTime: DateTime(2026, 1, 10)),
        ];

        final result = AnalyticsAggregator.monthlyTrends(
          txs,
          months: 3,
          now: now,
        );

        expect(result.length, 3);
        expect(result.map((m) => m.month.month), [1, 2, 3]);
        expect(result[0].incomeMinor, Money.fromMajor(5000)); // January
        expect(result[1].incomeMinor, 0); // February — no data
        expect(result[1].expenseMinor, 0);
        expect(result[2].expenseMinor, Money.fromMajor(100)); // March
      },
    );
  });

  group('periodComparison', () {
    test(
      'compares current period expense to the immediately preceding period of equal length',
      () {
        final txs = [
          expense(
            id: '1',
            category: 'Food',
            amount: 1000,
            dateTime: DateTime(2026, 3, 5),
          ), // current
          expense(
            id: '2',
            category: 'Food',
            amount: 400,
            dateTime: DateTime(2026, 2, 5),
          ), // previous
          income(
            id: '3',
            amount: 99999,
            dateTime: DateTime(2026, 3, 6),
          ), // must be ignored
        ];

        final result = AnalyticsAggregator.periodComparison(
          txs,
          DateTime(2026, 3, 1),
          DateTime(2026, 3, 31),
        );

        expect(result.currentMinor, Money.fromMajor(1000));
        expect(result.previousMinor, Money.fromMajor(400));
        expect(result.deltaPercent, closeTo(150, 0.01)); // (1000-400)/400 * 100
      },
    );

    test(
      'deltaPercent is null when there was no previous spend (avoids divide-by-zero)',
      () {
        final txs = [
          expense(
            id: '1',
            category: 'Food',
            amount: 1000,
            dateTime: DateTime(2026, 3, 5),
          ),
        ];

        final result = AnalyticsAggregator.periodComparison(
          txs,
          DateTime(2026, 3, 1),
          DateTime(2026, 3, 31),
        );

        expect(result.previousMinor, 0);
        expect(result.deltaPercent, isNull);
      },
    );
  });

  group('peakSpendingDay / weekdayAverages', () {
    test('identifies the weekday with the highest average expense', () {
      // 2026-03-02 is a Monday, 2026-03-06 is a Friday.
      final txs = [
        expense(
          id: '1',
          category: 'Food',
          amount: 100,
          dateTime: DateTime(2026, 3, 2),
        ), // Mon
        expense(
          id: '2',
          category: 'Food',
          amount: 500,
          dateTime: DateTime(2026, 3, 6),
        ), // Fri
        expense(
          id: '3',
          category: 'Food',
          amount: 700,
          dateTime: DateTime(2026, 3, 13),
        ), // Fri
      ];

      final peak = AnalyticsAggregator.peakSpendingDay(txs);

      expect(peak, isNotNull);
      expect(peak!.weekday, DateTime.friday);
      expect(peak.averageMinor, Money.fromMajor(600)); // (500+700)/2
    });

    test('returns null when there is no expense data', () {
      expect(AnalyticsAggregator.peakSpendingDay([]), isNull);
    });
  });
}
