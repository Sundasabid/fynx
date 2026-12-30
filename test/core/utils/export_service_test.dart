import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/money/money.dart';
import 'package:penny/core/utils/analytics_aggregator.dart';
import 'package:penny/core/utils/export_service.dart';
import 'package:penny/domain/entities/transaction.dart';

void main() {
  group('ExportService.historyCsv', () {
    test(
      'produces a header row plus one row per transaction, correct column values',
      () {
        final txs = [
          TransactionEntity.manualExpense(
            id: '1',
            merchant: 'Corner Store',
            category: 'Groceries',
            amountMinor: Money.fromMajor(450.5),
            dateTime: DateTime(2026, 3, 10, 14, 30),
            paymentMethod: 'Cash',
          ),
          TransactionEntity.manualIncome(
            id: '2',
            merchant: 'Employer',
            category: 'Salary',
            amountMinor: Money.fromMajor(50000),
            dateTime: DateTime(2026, 3, 1, 9, 0),
            paymentMethod: 'Bank',
          ),
        ];

        final csv = ExportService.historyCsv(txs);
        final lines = csv.split('\r\n')..removeWhere((l) => l.isEmpty);

        expect(lines[0], 'Date,Merchant,Category,Type,Amount,Payment Method');
        expect(lines[1], contains('Corner Store'));
        expect(lines[1], contains('Groceries'));
        expect(lines[1], contains('Expense'));
        expect(lines[1], contains('450.50'));
        expect(lines[2], contains('Employer'));
        expect(lines[2], contains('Income'));
        expect(lines[2], contains('50000.00'));
      },
    );

    test('produces just the header row for an empty transaction list', () {
      final csv = ExportService.historyCsv([]);
      final lines = csv.split('\r\n')..removeWhere((l) => l.isEmpty);
      expect(lines.length, 1);
      expect(lines[0], 'Date,Merchant,Category,Type,Amount,Payment Method');
    });

    test(
      'a merchant name containing a comma is quoted so the CSV column count stays correct',
      () {
        final txs = [
          TransactionEntity.manualExpense(
            id: '1',
            merchant: 'Smith, Jones & Co',
            category: 'Services',
            amountMinor: Money.fromMajor(100),
            dateTime: DateTime(2026, 3, 10),
            paymentMethod: 'Card',
          ),
        ];
        final csv = ExportService.historyCsv(txs);
        final lines = csv.split('\r\n')..removeWhere((l) => l.isEmpty);
        // A naive unquoted comma would split "Smith, Jones & Co" into two
        // fields, throwing off every column after it.
        expect(lines[1], contains('"Smith, Jones & Co"'));
      },
    );
  });

  group('ExportService.analyticsSummaryCsv', () {
    test(
      'includes both the category breakdown and monthly trends sections',
      () {
        final csv = ExportService.analyticsSummaryCsv(
          categoryTotals: const [
            CategoryTotal(category: 'Food', totalMinor: 120000),
            CategoryTotal(category: 'Transport', totalMinor: 80000),
          ],
          monthlyTotals: [
            MonthlyTotal(
              month: DateTime(2026, 2, 1),
              incomeMinor: 5000000,
              expenseMinor: 2000000,
            ),
          ],
          currencyCode: 'PKR',
        );

        expect(csv, contains('Category Breakdown'));
        expect(csv, contains('Food'));
        expect(csv, contains('1200.00'));
        expect(csv, contains('Monthly Trends'));
        expect(csv, contains('February 2026'));
        expect(csv, contains('50000.00'));
      },
    );
  });
}
