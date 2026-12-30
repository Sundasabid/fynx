// Audit reference: AUDIT_REPORT.md — H35. Detection counted repeats and
// nothing else, so a corner shop visited three times in ninety days was
// listed as a subscription and its average went into the "fixed costs" total
// the co-pilot states.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/detected_subscription.dart';
import 'package:penny/domain/entities/transaction.dart';

void main() {
  TransactionEntity tx({
    required String merchant,
    required int amountMinor,
    required int index,
    bool isIncome = false,
  }) => TransactionEntity(
    id: '$merchant$index',
    merchant: merchant,
    category: 'Other',
    amountMinor: amountMinor,
    dateTime: DateTime(2026, 12, 1).add(Duration(days: index * 30)),
    paymentMethod: 'Card',
    source: TransactionSource.manual,
    isIncome: isIncome,
  );

  test('a merchant charging about the same each month is a subscription', () {
    final found = DetectedSubscription.detect([
      tx(merchant: 'Netflix', amountMinor: 110000, index: 0),
      tx(merchant: 'Netflix', amountMinor: 110000, index: 1),
      tx(merchant: 'Netflix', amountMinor: 115000, index: 2),
    ]);

    expect(found, hasLength(1));
    expect(found.single.merchant, 'Netflix');
    expect(found.single.occurrences, 3);
    expect(found.single.avgAmountMinor, (110000 + 110000 + 115000) ~/ 3);
  });

  test('a shop with three unrelated amounts is not', () {
    final found = DetectedSubscription.detect([
      tx(merchant: 'Corner Shop', amountMinor: 15000, index: 0),
      tx(merchant: 'Corner Shop', amountMinor: 250000, index: 1),
      tx(merchant: 'Corner Shop', amountMinor: 48000, index: 2),
    ]);

    expect(found, isEmpty);
  });

  test('two charges are not a pattern', () {
    final found = DetectedSubscription.detect([
      tx(merchant: 'Spotify', amountMinor: 50000, index: 0),
      tx(merchant: 'Spotify', amountMinor: 50000, index: 1),
    ]);

    expect(found, isEmpty);
  });

  test('a price rise within a fifth still counts', () {
    final found = DetectedSubscription.detect([
      tx(merchant: 'Gym', amountMinor: 300000, index: 0),
      tx(merchant: 'Gym', amountMinor: 300000, index: 1),
      tx(merchant: 'Gym', amountMinor: 340000, index: 2),
    ]);

    expect(found, hasLength(1));
  });

  test("keeps the merchant's own spelling", () {
    final found = DetectedSubscription.detect([
      for (var i = 0; i < 3; i++)
        tx(merchant: 'HBL', amountMinor: 20000, index: i),
    ]);

    // Capitalising the lower-cased key used to turn this into "Hbl".
    expect(found.single.merchant, 'HBL');
  });

  test('income is never a subscription', () {
    final found = DetectedSubscription.detect([
      for (var i = 0; i < 4; i++)
        tx(
          merchant: 'Employer',
          amountMinor: 10000000,
          index: i,
          isIncome: true,
        ),
    ]);

    expect(found, isEmpty);
  });

  test('lists the dearest first and caps the list', () {
    final found = DetectedSubscription.detect([
      for (var merchant = 0; merchant < 12; merchant++)
        for (var i = 0; i < 3; i++)
          tx(
            merchant: 'Service $merchant',
            amountMinor: 10000 * (merchant + 1),
            index: i,
          ),
    ]);

    expect(found, hasLength(DetectedSubscription.maxDetected));
    expect(found.first.avgAmountMinor, 120000);
    expect(found.last.avgAmountMinor, 30000);
  });
}
