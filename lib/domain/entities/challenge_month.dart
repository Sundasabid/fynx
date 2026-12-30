import 'package:equatable/equatable.dart';

import 'penny_challenge.dart';

/// One month's challenges, for the completion trend.
class ChallengeMonth extends Equatable {
  const ChallengeMonth({
    required this.month,
    required this.total,
    required this.completed,
  });

  /// Local midnight on the first of the month.
  final DateTime month;

  final int total;
  final int completed;

  /// Buckets [challenges] into the last [months] months, oldest first.
  ///
  /// The chart used to group by `weekStart.month` alone, with no year, so a
  /// challenge from last December was counted in this December's bar: a trend
  /// over "the last four months" that silently merged the same month from
  /// every year the account had existed. The month is also read in local time
  /// — `weekStart` is UTC, and which month a week belongs to is the person's
  /// own calendar (CLAUDE.md §5).
  static List<ChallengeMonth> lastMonths(
    List<PennyChallenge> challenges, {
    int months = 4,
    DateTime? now,
  }) {
    final today = (now ?? DateTime.now()).toLocal();
    final buckets = <DateTime, ({int total, int completed})>{};

    for (var back = months - 1; back >= 0; back--) {
      buckets[DateTime(today.year, today.month - back, 1)] = (
        total: 0,
        completed: 0,
      );
    }

    for (final challenge in challenges) {
      final week = challenge.weekStart.toLocal();
      final key = DateTime(week.year, week.month, 1);
      final bucket = buckets[key];
      if (bucket == null) continue;
      buckets[key] = (
        total: bucket.total + 1,
        completed: bucket.completed + (challenge.isCompleted ? 1 : 0),
      );
    }

    return [
      for (final entry in buckets.entries)
        ChallengeMonth(
          month: entry.key,
          total: entry.value.total,
          completed: entry.value.completed,
        ),
    ];
  }

  @override
  List<Object?> get props => [month, total, completed];
}
