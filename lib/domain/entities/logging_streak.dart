import 'package:equatable/equatable.dart';

import '../../core/utils/local_dates.dart';
import 'transaction.dart';

/// How many days in a row the person has recorded something.
///
/// Pure Dart and its own type so the arithmetic is tested without a widget:
/// it used to run inside `build`, under three nested `BlocBuilder`s, so a
/// sort and a set over the whole recent window were redone on every emit of
/// any of three blocs (CLAUDE.md §1).
class LoggingStreak extends Equatable {
  const LoggingStreak(this.days);

  final int days;

  /// The run of consecutive days ending today or yesterday.
  ///
  /// Yesterday counts as the end of a live streak: someone who has not opened
  /// the app yet today has not broken anything. A gap before that ends it.
  factory LoggingStreak.from(
    List<TransactionEntity> transactions, {
    DateTime? now,
  }) {
    if (transactions.isEmpty) return const LoggingStreak(0);

    // The person's own days, not UTC's: an entry at 2 a.m. local is stored
    // as the evening before, which used to break a streak that was in fact
    // unbroken (CLAUDE.md §5).
    final days =
        transactions
            .map(
              (transaction) => LocalDates.startOfLocalDay(transaction.dateTime),
            )
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a));

    final today = LocalDates.startOfLocalDay(now ?? DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    if (days.first.isBefore(yesterday)) return const LoggingStreak(0);

    var streak = 0;
    var expected = days.first;
    for (final day in days) {
      if (day != expected) break;
      streak++;
      expected = expected.subtract(const Duration(days: 1));
    }
    return LoggingStreak(streak);
  }

  /// `3 Days`, or `1 Day`.
  String get label => days == 1 ? '1 Day' : '$days Days';

  @override
  List<Object?> get props => [days];
}
