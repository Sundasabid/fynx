import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/utils/export_service.dart';
import 'package:penny/core/utils/insight_engine.dart';
import 'package:penny/domain/entities/transaction.dart';

/// The three computations audit M8 moved off the UI isolate.
///
/// What is asserted here is not what they produce — their own tests do that —
/// but that they *can* run on another isolate at all. Code that reaches a
/// platform channel, a root-bundle asset or any Flutter binding throws there,
/// and nothing in the signature says which code does. A test is the only way
/// to know, and the only way to find out when a later change breaks it.
void main() {
  List<TransactionEntity> txns(int n) => [
    for (var i = 0; i < n; i++)
      TransactionEntity(
        id: 't$i',
        merchant: 'Merchant $i',
        category: ['Food', 'Travel', 'Bills', 'Fun'][i % 4],
        amountMinor: 1000 + (i * 137) % 90000,
        dateTime: DateTime.now().subtract(Duration(hours: i * 7)),
        paymentMethod: 'Cash',
        source: TransactionSource.manual,
        isIncome: i % 9 == 0,
      ),
  ];

  test('the PDF renders on another isolate', () async {
    final sample = txns(40);

    final bytes = await Isolate.run(
      () => ExportService.historyPdf(
        transactions: sample,
        start: DateTime.now().subtract(const Duration(days: 30)),
        end: DateTime.now(),
        currencyCode: 'PKR',
      ),
    );

    // A real document, not an empty one: the `pdf` package's built-in
    // Helvetica is compiled in rather than loaded as an asset, which is what
    // makes this possible.
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });

  test('the CSV builds on another isolate', () async {
    final sample = txns(40);

    final csv = await Isolate.run(() => ExportService.historyCsv(sample));

    expect(csv, contains('Merchant 1'));
  });

  group('insights', () {
    test('run on another isolate and come back', () async {
      final insights = await InsightEngine.generateOffThread(
        transactions: txns(60),
        currentMonth: DateTime.now(),
        currencySymbol: r'$',
        windowDays: 90,
      );

      expect(insights, isNotEmpty);
    });

    test('match what the same window produces on this one', () async {
      final sample = txns(60);
      final month = DateTime.now();

      final offThread = await InsightEngine.generateOffThread(
        transactions: sample,
        currentMonth: month,
        currencySymbol: r'$',
        windowDays: 90,
      );
      final onThread = InsightEngine(
        transactions: sample,
        currentMonth: month,
        currencySymbol: r'$',
        windowDays: 90,
      ).generateInsights();

      expect(offThread.map((i) => i.id), onThread.map((i) => i.id));
    });

    test('skip the isolate entirely for an empty window', () async {
      // A new account is in this state, and an isolate for nothing is pure
      // overhead.
      final insights = await InsightEngine.generateOffThread(
        transactions: const [],
        currentMonth: DateTime.now(),
        currencySymbol: r'$',
        windowDays: 90,
      );

      expect(insights, isEmpty);
    });
  });
}
