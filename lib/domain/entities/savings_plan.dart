import 'package:equatable/equatable.dart';

import 'planned_purchase.dart';

/// What someone has to put aside to reach a planned purchase, and how far
/// along they are.
///
/// The screen used to read these off the AI's reply, looking for
/// `DAILY_TARGET:` and `WEEKLY_TARGET:` lines that the server's prompt never
/// asks for, so both read `0 PKR` on every plan ever shown. They are not the
/// model's to supply: they are arithmetic on the amount and the dates, which
/// the app already has.
class SavingsPlan extends Equatable {
  const SavingsPlan({
    required this.daysRemaining,
    required this.totalDays,
    required this.dailyTargetMinor,
    required this.weeklyTargetMinor,
  });

  /// Works the plan out for [purchase] as of [now].
  factory SavingsPlan.of(PlannedPurchase purchase, {DateTime? now}) {
    // Local days on both sides: the entity holds UTC, and "how many days
    // until the 25th" is the person's own calendar (CLAUDE.md §5).
    final today = _localDay(now ?? DateTime.now());
    final target = _localDay(purchase.targetDate);
    final start = _localDay(purchase.createdAt);

    final daysRemaining = target.difference(today).inDays;
    final totalDays = target.difference(start).inDays;

    // Not `.abs()`: a target date that has passed is overdue, and the screen
    // used to count the days back up again as though it were still ahead.
    final daysToSaveOver = daysRemaining > 0 ? daysRemaining : 0;

    return SavingsPlan(
      daysRemaining: daysRemaining,
      totalDays: totalDays > 0 ? totalDays : 0,
      dailyTargetMinor: daysToSaveOver == 0
          ? null
          : (purchase.amountMinor / daysToSaveOver).ceil(),
      weeklyTargetMinor: daysToSaveOver == 0
          ? null
          : (purchase.amountMinor / (daysToSaveOver / 7)).ceil(),
    );
  }

  /// Days left until the target date. Negative once it has passed.
  final int daysRemaining;

  /// Days from when the plan was made to the target date.
  final int totalDays;

  /// What to set aside each day, in minor units, or null once the date has
  /// passed — there is no daily amount that reaches a target in no days, and
  /// showing `0 PKR` would say there is nothing to do.
  final int? dailyTargetMinor;

  /// The same per week.
  final int? weeklyTargetMinor;

  /// Whether the target date is behind us.
  bool get isOverdue => daysRemaining < 0;

  /// Whether it is today.
  bool get isDueToday => daysRemaining == 0;

  /// How much of the saving time has gone, from 0 to 1.
  ///
  /// The bar used to be a hardcoded `value: 0.25`, so "Timeline Progress"
  /// read a quarter done on the day a plan was made and on the day it was
  /// due.
  double get elapsedFraction {
    if (totalDays <= 0) return isOverdue || isDueToday ? 1 : 0;
    final elapsed = totalDays - daysRemaining;
    return (elapsed / totalDays).clamp(0.0, 1.0);
  }

  static DateTime _localDay(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  @override
  List<Object?> get props => [
    daysRemaining,
    totalDays,
    dailyTargetMinor,
    weeklyTargetMinor,
  ];
}
