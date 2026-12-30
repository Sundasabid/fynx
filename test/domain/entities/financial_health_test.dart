// Audit reference: AUDIT_REPORT.md — H35. The consistency part of the score
// took "standard deviation" to be half the variance. Variance of amounts in
// paise runs to the billions, so the term was always far below zero and
// clamped there: thirty per cent of every score, for everyone with more than
// five expenses, was a flat zero.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/financial_health.dart';
import 'package:penny/domain/entities/transaction.dart';

void main() {
  final now = DateTime(2026, 12, 20, 12);

  TransactionEntity tx({
    required int amountMinor,
    String id = 't',
    bool isIncome = false,
    int daysAgo = 1,
  }) => TransactionEntity(
    id: '$id$amountMinor$daysAgo',
    merchant: 'Shop',
    category: 'Food',
    amountMinor: amountMinor,
    dateTime: now.subtract(Duration(days: daysAgo)),
    paymentMethod: 'Cash',
    source: TransactionSource.manual,
    isIncome: isIncome,
  );

  test('an empty account is neither good nor bad', () {
    final health = FinancialHealth.from(const [], now: now);

    expect(health.score, FinancialHealth.neutralScore);
  });

  group('consistency', () {
    test('is full marks when every expense is the same size', () {
      final health = FinancialHealth.from([
        for (var i = 1; i <= 8; i++) tx(id: 'e$i', amountMinor: 50000),
      ], now: now);

      expect(health.consistency, 100);
    });

    test('is not zero merely because the amounts are in paise', () {
      // 1,000 and 1,500 rupees about a mean of 1,250: a coefficient of
      // variation of 20%, so 80 out of 100. Half the variance would have
      // read as 12,500,000% and clamped the whole term to zero.
      final health = FinancialHealth.from([
        for (var i = 1; i <= 4; i++) tx(id: 'a$i', amountMinor: 100000),
        for (var i = 1; i <= 4; i++) tx(id: 'b$i', amountMinor: 150000),
      ], now: now);

      expect(health.consistency, closeTo(80, 0.001));
    });

    test('falls as the spread widens', () {
      final even = FinancialHealth.from([
        for (var i = 1; i <= 6; i++) tx(id: 'e$i', amountMinor: 100000),
        tx(id: 'x', amountMinor: 110000),
      ], now: now);
      final wild = FinancialHealth.from([
        for (var i = 1; i <= 6; i++) tx(id: 'w$i', amountMinor: 10000),
        tx(id: 'y', amountMinor: 900000),
      ], now: now);

      expect(even.consistency, greaterThan(wild.consistency));
    });

    test('sits at the middle until there are enough expenses to judge', () {
      final health = FinancialHealth.from([
        tx(id: 'a', amountMinor: 10000),
        tx(id: 'b', amountMinor: 900000),
      ], now: now);

      expect(health.consistency, 50);
    });
  });

  group('the whole score', () {
    test('is high for someone saving steadily and logging daily', () {
      final health = FinancialHealth.from([
        tx(id: 'pay', amountMinor: 10000000, isIncome: true, daysAgo: 29),
        for (var day = 1; day <= 28; day++)
          tx(id: 'd$day', amountMinor: 50000, daysAgo: day),
      ], now: now);

      expect(health.savings, closeTo(86, 1));
      expect(health.consistency, 100);
      expect(health.activity, greaterThan(90));
      expect(health.score, greaterThan(90));
    });

    test('is not dragged to the floor by the old variance mistake', () {
      // Ordinary spending: several different amounts over a month. Before
      // the fix this scored zero on three tenths of the total whatever the
      // person did.
      final health = FinancialHealth.from([
        tx(id: 'pay', amountMinor: 5000000, isIncome: true, daysAgo: 25),
        tx(id: 'a', amountMinor: 120000, daysAgo: 20),
        tx(id: 'b', amountMinor: 85000, daysAgo: 15),
        tx(id: 'c', amountMinor: 143000, daysAgo: 12),
        tx(id: 'd', amountMinor: 97000, daysAgo: 9),
        tx(id: 'e', amountMinor: 110000, daysAgo: 6),
        tx(id: 'f', amountMinor: 132000, daysAgo: 3),
      ], now: now);

      expect(health.consistency, greaterThan(70));
      expect(health.score, greaterThan(50));
    });

    test('spending everything that came in scores nothing for savings', () {
      final health = FinancialHealth.from([
        tx(id: 'pay', amountMinor: 100000, isIncome: true, daysAgo: 10),
        tx(id: 'out', amountMinor: 100000, daysAgo: 9),
      ], now: now);

      expect(health.savings, 0);
    });
  });
}
