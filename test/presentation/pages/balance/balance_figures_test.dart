// The arithmetic behind the balance screen, now that it is out of build()
// and can be read on its own (audit M9).
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/transaction.dart';
import 'package:penny/presentation/pages/balance/balance_figures.dart';

TransactionEntity _tx({
  String id = 't1',
  int amountMinor = 500000,
  bool isIncome = false,
  String category = 'Groceries',
  DateTime? on,
}) => TransactionEntity(
  id: id,
  merchant: 'Shop',
  category: category,
  amountMinor: amountMinor,
  dateTime: on ?? DateTime(2026, 6, 15),
  paymentMethod: 'Cash',
  isIncome: isIncome,
  source: TransactionSource.manual,
);

void main() {
  final now = DateTime(2026, 6, 20);

  group('the window', () {
    test('this month keeps only this month, and says so in every figure', () {
      final figures = BalanceFigures.from(
        all: [
          _tx(id: 'a', amountMinor: 300000, on: DateTime(2026, 6, 2)),
          _tx(id: 'b', amountMinor: 900000, on: DateTime(2026, 5, 28)),
          _tx(
            id: 'c',
            amountMinor: 1000000,
            isIncome: true,
            on: DateTime(2026, 6, 1),
          ),
        ],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 0,
      );

      expect(figures.windowed.map((t) => t.id), ['a', 'c']);
      expect(figures.incomeMinor, 1000000);
      expect(figures.expenseMinor, 300000);
      expect(figures.balanceMinor, 700000);
    });

    test('all time keeps the lot', () {
      final figures = BalanceFigures.from(
        all: [
          _tx(id: 'a', amountMinor: 300000, on: DateTime(2026, 6, 2)),
          _tx(id: 'b', amountMinor: 900000, on: DateTime(2026, 5, 28)),
        ],
        monthOnly: false,
        now: now,
        lockedInVaultsMinor: 0,
      );

      expect(figures.expenseMinor, 1200000);
    });

    test('the same month a year earlier is not this month', () {
      final figures = BalanceFigures.from(
        all: [_tx(amountMinor: 400000, on: DateTime(2025, 6, 15))],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 0,
      );

      expect(figures.windowed, isEmpty);
      expect(figures.expenseMinor, 0);
    });
  });

  group('what is safe to spend', () {
    test('is the balance less whatever the vaults hold', () {
      final figures = BalanceFigures.from(
        all: [_tx(amountMinor: 1000000, isIncome: true)],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 400000,
      );

      expect(figures.balanceMinor, 1000000);
      expect(figures.lockedInVaultsMinor, 400000);
      expect(figures.safeToSpendMinor, 600000);
    });

    test('goes negative when the vaults hold more than there is', () {
      final figures = BalanceFigures.from(
        all: [_tx(amountMinor: 100000, isIncome: true)],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 500000,
      );

      // Not clamped to zero. A user who has over-committed to a vault needs
      // to see that, not a comfortable nought.
      expect(figures.safeToSpendMinor, -400000);
    });
  });

  group('the largest expense', () {
    test('is the biggest spend in the window, income ignored', () {
      final figures = BalanceFigures.from(
        all: [
          _tx(id: 'a', amountMinor: 300000),
          _tx(id: 'b', amountMinor: 2000000, isIncome: true),
          _tx(id: 'c', amountMinor: 700000, category: 'Rent'),
        ],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 0,
      );

      expect(figures.largestExpense?.id, 'c');
      expect(figures.largestExpense?.category, 'Rent');
    });

    test('is nothing at all when only income came in', () {
      final figures = BalanceFigures.from(
        all: [_tx(amountMinor: 500000, isIncome: true)],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 0,
      );

      expect(figures.largestExpense, isNull);
    });

    test('is nothing at all with no transactions', () {
      final figures = BalanceFigures.from(
        all: const [],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 0,
      );

      expect(figures.largestExpense, isNull);
      expect(figures.incomeMinor, 0);
      expect(figures.expenseMinor, 0);
      expect(figures.balanceMinor, 0);
      expect(figures.topCategoriesMinor, isEmpty);
    });
  });

  group('the weekly cash flow', () {
    test('is the last seven days whatever window is showing', () {
      final monthly = BalanceFigures.from(
        all: [_tx(on: DateTime.now())],
        monthOnly: true,
        now: now,
        lockedInVaultsMinor: 0,
      );
      final allTime = BalanceFigures.from(
        all: [_tx(on: DateTime.now())],
        monthOnly: false,
        now: now,
        lockedInVaultsMinor: 0,
      );

      // Seven days is what the chart's own heading says it is, so the
      // month switch does not reach it.
      expect(monthly.dailyFlowMinor.length, 7);
      expect(allTime.dailyFlowMinor.length, 7);
    });
  });
}
