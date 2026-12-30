// Audit reference: AUDIT_REPORT.md — H27. The streak arithmetic, lifted out
// of a `build` method so it can be checked at all.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/logging_streak.dart';
import 'package:penny/domain/entities/transaction.dart';

TransactionEntity _on(DateTime when) => TransactionEntity(
  id: when.toIso8601String(),
  merchant: 'Shop',
  category: 'Groceries',
  amountMinor: 10000,
  dateTime: when,
  paymentMethod: 'Cash',
  isIncome: false,
  source: TransactionSource.manual,
);

void main() {
  final now = DateTime(2026, 12, 30, 14, 30);
  DateTime day(int daysAgo) =>
      DateTime(2026, 12, 30).subtract(Duration(days: daysAgo));

  test('no transactions is no streak', () {
    expect(LoggingStreak.from(const [], now: now).days, 0);
  });

  test('today alone is one day', () {
    expect(LoggingStreak.from([_on(day(0))], now: now).days, 1);
  });

  test('several entries on the same day still count once', () {
    expect(
      LoggingStreak.from([
        _on(DateTime(2026, 12, 30, 8)),
        _on(DateTime(2026, 12, 30, 13)),
        _on(DateTime(2026, 12, 30, 21)),
      ], now: now).days,
      1,
    );
  });

  test('consecutive days run together', () {
    expect(
      LoggingStreak.from([
        _on(day(0)),
        _on(day(1)),
        _on(day(2)),
      ], now: now).days,
      3,
    );
  });

  test('a gap ends the run', () {
    expect(
      LoggingStreak.from([
        _on(day(0)),
        _on(day(1)),
        _on(day(4)),
        _on(day(5)),
      ], now: now).days,
      2,
    );
  });

  test('yesterday still counts: a day not opened yet is not a day missed', () {
    expect(LoggingStreak.from([_on(day(1)), _on(day(2))], now: now).days, 2);
  });

  test('nothing since the day before yesterday is no streak', () {
    expect(LoggingStreak.from([_on(day(2)), _on(day(3))], now: now).days, 0);
  });

  test('the order the transactions arrive in makes no difference', () {
    expect(
      LoggingStreak.from([
        _on(day(2)),
        _on(day(0)),
        _on(day(1)),
      ], now: now).days,
      3,
    );
  });

  test('one day reads as a day, not as days', () {
    expect(const LoggingStreak(1).label, '1 Day');
    expect(const LoggingStreak(0).label, '0 Days');
    expect(const LoggingStreak(12).label, '12 Days');
  });
}
