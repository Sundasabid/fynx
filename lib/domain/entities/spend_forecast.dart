import 'package:equatable/equatable.dart';

import 'transaction.dart';

/// The month's spending so far, and the line that carries it to month end.
///
/// Pure Dart and its own type so the arithmetic is tested without a widget:
/// two cumulative loops, a bridge point and the axis maximum all used to run
/// inside the chart's `build` (CLAUDE.md §1, audit H32).
///
/// It also settles a disagreement the screen used to have with itself. The
/// badge above the chart showed the projection the co-pilot worked out from
/// the whole month's records, while the grey line was drawn from a daily
/// average computed here — two different figures for the same claim, on the
/// same card. The line now ends exactly where the badge says it will.
class SpendForecast extends Equatable {
  const SpendForecast._({
    required this.cumulativeMinor,
    required this.projectedMinor,
    required this.daysInMonth,
    required this.projectedMonthEndMinor,
  });

  /// Fewer days than this and a projection is guesswork, not a forecast.
  static const int minimumDays = 3;

  /// The month's spend so far, day by day, from a window of transactions.
  ///
  /// On the person's own calendar. The co-pilot read `.month` and `.day`
  /// straight off timestamps that are held in UTC, so east of UTC an entry
  /// made in the small hours fell on the day before — and one made in the
  /// first hours of the 1st fell in the month before and was left out of the
  /// month altogether (audit H13, H35).
  static List<int> dailySpendThisMonth(
    List<TransactionEntity> transactions, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final daysElapsed = today.day;
    final dailyMinor = List<int>.filled(daysElapsed, 0);

    for (final tx in transactions) {
      if (tx.isIncome) continue;
      final local = tx.dateTime.toLocal();
      if (local.month != today.month || local.year != today.year) continue;

      final dayIndex = local.day - 1;
      if (dayIndex >= 0 && dayIndex < daysElapsed) {
        dailyMinor[dayIndex] += tx.amountMinor;
      }
    }
    return dailyMinor;
  }

  /// Where the month ends at the pace so far, in minor units.
  ///
  /// Zero before the third of the month: two days of spending says more
  /// about one shopping trip than about the month.
  static int projectedMonthEnd(
    List<TransactionEntity> transactions, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    if (today.day < 3) return 0;

    var spentMinor = 0;
    for (final tx in transactions) {
      if (tx.isIncome) continue;
      final local = tx.dateTime.toLocal();
      if (local.month != today.month || local.year != today.year) continue;
      spentMinor += tx.amountMinor;
    }
    if (spentMinor <= 0) return 0;

    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;
    return (spentMinor ~/ today.day) * daysInMonth;
  }

  /// Reads the day-by-day spend of the month so far.
  ///
  /// [dailySpendMinor] holds one entry per elapsed day, oldest first;
  /// [projectedMonthEndMinor] is the co-pilot's own month-end figure, and 0
  /// when it has none.
  factory SpendForecast.from({
    required List<int> dailySpendMinor,
    required int projectedMonthEndMinor,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final daysInMonth = DateTime(today.year, today.month + 1, 0).day;

    // A list longer than the month cannot be plotted against it.
    final elapsed = dailySpendMinor.length <= daysInMonth
        ? dailySpendMinor
        : dailySpendMinor.sublist(0, daysInMonth);

    final cumulative = <int>[];
    var runningMinor = 0;
    for (final dayMinor in elapsed) {
      runningMinor += dayMinor;
      cumulative.add(runningMinor);
    }

    return SpendForecast._(
      cumulativeMinor: List<int>.unmodifiable(cumulative),
      projectedMinor: List<int>.unmodifiable(
        _project(
          spentSoFarMinor: runningMinor,
          elapsedDays: cumulative.length,
          daysInMonth: daysInMonth,
          projectedMonthEndMinor: projectedMonthEndMinor,
        ),
      ),
      daysInMonth: daysInMonth,
      projectedMonthEndMinor: projectedMonthEndMinor,
    );
  }

  /// The remaining days, as a straight line from what has been spent to the
  /// figure the month is expected to end on.
  ///
  /// Empty when there is nothing to draw: no days left, or a projection that
  /// is not above what has already gone — a forecast line that slopes down
  /// says spending will be undone, which cannot happen.
  static List<int> _project({
    required int spentSoFarMinor,
    required int elapsedDays,
    required int daysInMonth,
    required int projectedMonthEndMinor,
  }) {
    final remainingDays = daysInMonth - elapsedDays;
    if (remainingDays <= 0) return const [];
    if (projectedMonthEndMinor <= spentSoFarMinor) return const [];

    final toSpendMinor = projectedMonthEndMinor - spentSoFarMinor;
    return [
      for (var day = 1; day <= remainingDays; day++)
        spentSoFarMinor + (toSpendMinor * day) ~/ remainingDays,
    ];
  }

  /// Cumulative spend, one entry per elapsed day. In minor units (paise).
  final List<int> cumulativeMinor;

  /// Cumulative spend for each day still to come. In minor units (paise).
  final List<int> projectedMinor;

  final int daysInMonth;

  /// The co-pilot's own month-end figure, in minor units (paise).
  final int projectedMonthEndMinor;

  /// False until there are enough days to say anything about the month.
  bool get hasEnoughData => cumulativeMinor.length >= minimumDays;

  /// In minor units (paise).
  int get spentSoFarMinor => cumulativeMinor.isEmpty ? 0 : cumulativeMinor.last;

  /// The index of the last day with real data, for the "TODAY" marker.
  int get todayIndex => cumulativeMinor.length - 1;

  /// The highest figure the chart has to fit, with headroom. Minor units.
  int get ceilingMinor {
    final highest = projectedMinor.isEmpty
        ? spentSoFarMinor
        : projectedMinor.last;
    return (highest * 1.15).round();
  }

  @override
  List<Object?> get props => [
    cumulativeMinor,
    projectedMinor,
    daysInMonth,
    projectedMonthEndMinor,
  ];
}
