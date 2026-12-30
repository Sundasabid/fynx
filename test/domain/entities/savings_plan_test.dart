// The purchase-plan screen used to read its two headline figures out of the
// AI's reply, looking for `DAILY_TARGET:` and `WEEKLY_TARGET:` lines the
// server's prompt never asks for. Both read 0 PKR on every plan ever shown,
// the timeline bar was a hardcoded 0.25, and the day count used `.abs()` so
// an overdue plan counted back up again.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/money/money.dart';
import 'package:penny/domain/entities/planned_purchase.dart';
import 'package:penny/domain/entities/savings_plan.dart';

PlannedPurchase purchase({
  required DateTime createdAt,
  required DateTime targetDate,
  num amount = 30000,
}) => PlannedPurchase(
  id: 'p1',
  name: 'Laptop',
  amountMinor: Money.fromMajor(amount),
  targetDate: targetDate,
  createdAt: createdAt,
);

void main() {
  group('the targets', () {
    test('divide what is left to save by the days left', () {
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 31),
          amount: 30000,
        ),
        now: DateTime(2026, 12, 1),
      );

      expect(plan.daysRemaining, 30);
      // 30,000 over 30 days.
      expect(plan.dailyTargetMinor, Money.fromMajor(1000));
      expect(plan.weeklyTargetMinor, Money.fromMajor(7000));
    });

    test('round up, so saving the shown amount actually gets there', () {
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 8),
          amount: 100,
        ),
        now: DateTime(2026, 12, 1),
      );

      // 10,000 paise over 7 days is 1428.57; rounding down would leave the
      // person four paise short of their own goal.
      expect(plan.dailyTargetMinor, 1429);
    });

    test('are absent once the date has passed, not zero', () {
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 10),
        ),
        now: DateTime(2026, 12, 20),
      );

      // "0 PKR a day" would say there is nothing left to do.
      expect(plan.dailyTargetMinor, isNull);
      expect(plan.weeklyTargetMinor, isNull);
      expect(plan.isOverdue, isTrue);
    });

    test('and on the day itself', () {
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 10),
        ),
        now: DateTime(2026, 12, 10),
      );

      expect(plan.isDueToday, isTrue);
      expect(plan.isOverdue, isFalse);
      expect(plan.dailyTargetMinor, isNull);
    });
  });

  group('the day count', () {
    test('goes negative past the target rather than counting back up', () {
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 10),
        ),
        now: DateTime(2026, 12, 13),
      );

      expect(plan.daysRemaining, -3);
    });

    test('counts calendar days, not 24-hour blocks', () {
      // Late on the 1st to early on the 3rd is under 36 hours, but it is two
      // days on the calendar, which is what someone saving daily counts.
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1, 23, 30),
          targetDate: DateTime(2026, 12, 3, 6),
        ),
        now: DateTime(2026, 12, 1, 23, 30),
      );

      expect(plan.daysRemaining, 2);
    });

    test('a UTC timestamp is counted in the person\'s own days', () {
      final target = DateTime(2026, 12, 10, 1).toUtc();
      final plan = SavingsPlan.of(
        purchase(createdAt: DateTime(2026, 12, 1).toUtc(), targetDate: target),
        now: DateTime(2026, 12, 9, 23),
      );

      // Due tomorrow where the person is, whatever the UTC date says.
      expect(plan.daysRemaining, 1);
    });
  });

  group('timeline progress', () {
    test('is nothing on the day the plan is made', () {
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 11),
        ),
        now: DateTime(2026, 12, 1),
      );

      expect(plan.elapsedFraction, 0);
    });

    test('is half way at the half way point', () {
      final plan = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 11),
        ),
        now: DateTime(2026, 12, 6),
      );

      expect(plan.elapsedFraction, 0.5);
    });

    test('is full on the target date and stays there', () {
      final onTheDay = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 11),
        ),
        now: DateTime(2026, 12, 11),
      );
      final after = SavingsPlan.of(
        purchase(
          createdAt: DateTime(2026, 12, 1),
          targetDate: DateTime(2026, 12, 11),
        ),
        now: DateTime(2027, 1, 1),
      );

      expect(onTheDay.elapsedFraction, 1.0);
      // Clamped: a bar cannot read past full.
      expect(after.elapsedFraction, 1.0);
    });

    test(
      'a plan made on its own target date is complete, not a divide by zero',
      () {
        final plan = SavingsPlan.of(
          purchase(
            createdAt: DateTime(2026, 12, 11),
            targetDate: DateTime(2026, 12, 11),
          ),
          now: DateTime(2026, 12, 11),
        );

        expect(plan.totalDays, 0);
        expect(plan.elapsedFraction, 1.0);
        expect(plan.elapsedFraction.isNaN, isFalse);
      },
    );
  });
}
