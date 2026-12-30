// Audit reference: AUDIT_REPORT.md — H32. The arithmetic behind the co-pilot's
// forecast used to live inside the chart's build method, where none of this
// could be asserted.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/spend_forecast.dart';

void main() {
  // December 2026 has 31 days.
  final tenthOfDecember = DateTime(2026, 12, 10);

  SpendForecast forecast({
    required List<int> daily,
    int projectedMonthEndMinor = 0,
    DateTime? now,
  }) => SpendForecast.from(
    dailySpendMinor: daily,
    projectedMonthEndMinor: projectedMonthEndMinor,
    now: now ?? tenthOfDecember,
  );

  group('enough to forecast', () {
    test('two days is not', () {
      expect(forecast(daily: const [100, 100]).hasEnoughData, isFalse);
    });

    test('three days is', () {
      expect(forecast(daily: const [100, 100, 100]).hasEnoughData, isTrue);
    });

    test('nothing at all is not', () {
      final empty = forecast(daily: const []);
      expect(empty.hasEnoughData, isFalse);
      expect(empty.spentSoFarMinor, 0);
    });
  });

  group('the month so far', () {
    test('adds up day by day', () {
      final month = forecast(daily: const [1000, 500, 2000]);

      expect(month.cumulativeMinor, [1000, 1500, 3500]);
      expect(month.spentSoFarMinor, 3500);
      expect(month.todayIndex, 2);
    });

    test('is clipped to the days the month actually has', () {
      final month = forecast(daily: List<int>.filled(40, 100));

      expect(month.cumulativeMinor, hasLength(31));
      expect(month.spentSoFarMinor, 3100);
      expect(month.projectedMinor, isEmpty);
    });
  });

  group('the projection', () {
    test('ends exactly on the figure the card states', () {
      final month = forecast(
        daily: List<int>.filled(10, 1000),
        projectedMonthEndMinor: 31000,
      );

      // 21 days left in December after the 10th.
      expect(month.projectedMinor, hasLength(21));
      expect(month.projectedMinor.last, 31000);
      expect(month.projectedMinor.first, greaterThan(month.spentSoFarMinor));
    });

    test('is nothing when the forecast is not above what is already spent', () {
      final month = forecast(
        daily: List<int>.filled(10, 1000),
        projectedMonthEndMinor: 9000,
      );

      expect(month.projectedMinor, isEmpty);
    });

    test('is nothing when the co-pilot has no figure to give', () {
      expect(forecast(daily: const [100, 100, 100]).projectedMinor, isEmpty);
    });

    test('is nothing on the last day of the month', () {
      final month = forecast(
        daily: List<int>.filled(31, 1000),
        projectedMonthEndMinor: 50000,
        now: DateTime(2026, 12, 31),
      );

      expect(month.projectedMinor, isEmpty);
      expect(month.spentSoFarMinor, 31000);
    });

    test('rises in equal steps across the days that are left', () {
      final month = forecast(
        daily: List<int>.filled(29, 1000),
        projectedMonthEndMinor: 31000,
      );

      // Two days left, one thousand to go on each.
      expect(month.projectedMinor, [30000, 31000]);
    });
  });

  group('the axis', () {
    test('leaves headroom above the projection', () {
      final month = forecast(
        daily: List<int>.filled(10, 1000),
        projectedMonthEndMinor: 31000,
      );

      expect(month.ceilingMinor, 35650);
    });

    test('leaves headroom above the spend when there is no projection', () {
      final month = forecast(daily: List<int>.filled(10, 1000));

      expect(month.ceilingMinor, 11500);
    });
  });
}
