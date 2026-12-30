// The three rules the subscription radar runs on: what a bill costs in a
// month, how near it is, and when it comes round again (audit H37).
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/subscription.dart';

SubscriptionEntity _sub({
  int amountMinor = 120000,
  BillingCycle cycle = BillingCycle.monthly,
  DateTime? nextDueDate,
}) => SubscriptionEntity(
  id: 'sub-1',
  name: 'Netflix',
  amountMinor: amountMinor,
  nextDueDate: nextDueDate ?? DateTime(2027, 1, 15),
  cycle: cycle,
  category: 'Entertainment',
);

void main() {
  group('what a bill costs in a month', () {
    test('a monthly bill costs what it bills', () {
      expect(_sub(amountMinor: 115000).monthlyEquivalentMinor, 115000);
    });

    test('a yearly bill is divided over twelve months', () {
      final sub = _sub(amountMinor: 1200000, cycle: BillingCycle.yearly);
      expect(sub.monthlyEquivalentMinor, 100000);
    });

    test('a weekly bill counts 52 weeks a year, not 48', () {
      // 1,000.00 a week is 4,333.33 a month. Four payments a month would
      // have stated 4,000.00 and left a week in every quarter unpaid for.
      final sub = _sub(amountMinor: 100000, cycle: BillingCycle.weekly);
      expect(sub.monthlyEquivalentMinor, 433333);
    });

    test('the total adds every cycle together', () {
      final total = SubscriptionEntity.totalMonthlyMinor([
        _sub(amountMinor: 115000),
        _sub(amountMinor: 1200000, cycle: BillingCycle.yearly),
      ]);
      expect(total, 215000);
    });

    test('an empty radar costs nothing', () {
      expect(SubscriptionEntity.totalMonthlyMinor(const []), 0);
    });
  });

  group('how near a bill is', () {
    test('counts whole days, ignoring the clock', () {
      final sub = _sub(nextDueDate: DateTime(2027, 1, 15, 23, 30));
      expect(sub.daysUntilDue(now: DateTime(2027, 1, 12, 1)), 3);
    });

    test('a bill due later today is nought days away, not one', () {
      final sub = _sub(nextDueDate: DateTime(2027, 1, 15, 22));
      expect(sub.daysUntilDue(now: DateTime(2027, 1, 15, 6)), 0);
    });

    test('a bill already past goes negative', () {
      final sub = _sub(nextDueDate: DateTime(2027, 1, 10));
      expect(sub.daysUntilDue(now: DateTime(2027, 1, 15)), -5);
    });
  });

  group('when it comes round again', () {
    test('a weekly bill moves on seven days', () {
      final sub = _sub(
        cycle: BillingCycle.weekly,
        nextDueDate: DateTime(2027, 1, 28),
      );
      expect(sub.nextCycleDueDate, DateTime(2027, 2, 4));
    });

    test('a monthly bill keeps its day of the month', () {
      final sub = _sub(nextDueDate: DateTime(2027, 1, 15));
      expect(sub.nextCycleDueDate, DateTime(2027, 2, 15));
    });

    test('a bill due on the 31st lands on the end of February', () {
      // DateTime(2027, 2, 31) is the 3rd of March: the old roll skipped
      // February altogether.
      final sub = _sub(nextDueDate: DateTime(2027, 1, 31));
      expect(sub.nextCycleDueDate, DateTime(2027, 2, 28));
    });

    test('and on the end of a leap February', () {
      final sub = _sub(nextDueDate: DateTime(2028, 1, 31));
      expect(sub.nextCycleDueDate, DateTime(2028, 2, 29));
    });

    test('a 31st bill is back on the 31st the month after', () {
      // Clamping may not be allowed to stick: the day belongs to the
      // original date, which copyWith only replaces once the bill is paid.
      final sub = _sub(nextDueDate: DateTime(2027, 3, 31));
      expect(sub.nextCycleDueDate, DateTime(2027, 4, 30));
    });

    test('December rolls into the new year', () {
      final sub = _sub(nextDueDate: DateTime(2027, 12, 15));
      expect(sub.nextCycleDueDate, DateTime(2028, 1, 15));
    });

    test('a yearly bill dated 29 February stays in February', () {
      final sub = _sub(
        cycle: BillingCycle.yearly,
        nextDueDate: DateTime(2028, 2, 29),
      );
      expect(sub.nextCycleDueDate, DateTime(2029, 2, 28));
    });

    test('a yearly bill otherwise keeps its date', () {
      final sub = _sub(
        cycle: BillingCycle.yearly,
        nextDueDate: DateTime(2027, 6, 10),
      );
      expect(sub.nextCycleDueDate, DateTime(2028, 6, 10));
    });
  });
}
