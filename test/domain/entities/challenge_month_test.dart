// The completion-trend chart grouped by `weekStart.month` with no year, so
// a challenge from last December was counted in this December's bar.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/challenge_month.dart';
import 'package:penny/domain/entities/penny_challenge.dart';

PennyChallenge challenge({
  required DateTime weekStart,
  bool isCompleted = false,
  String id = 'c',
}) => PennyChallenge(
  id: id,
  title: 'Skip one takeaway',
  description: 'Cook instead.',
  weekStart: weekStart,
  isCompleted: isCompleted,
);

void main() {
  final now = DateTime(2026, 12, 15);

  test('gives one bucket per month, oldest first', () {
    final months = ChallengeMonth.lastMonths(const [], now: now);

    expect(months, hasLength(4));
    expect(months.first.month, DateTime(2026, 9, 1));
    expect(months.last.month, DateTime(2026, 12, 1));
    expect(months.every((m) => m.total == 0), isTrue);
  });

  test('counts a month\'s challenges and how many were finished', () {
    final months = ChallengeMonth.lastMonths([
      challenge(weekStart: DateTime(2026, 12, 1), id: 'a', isCompleted: true),
      challenge(weekStart: DateTime(2026, 12, 8), id: 'b'),
      challenge(weekStart: DateTime(2026, 11, 3), id: 'c', isCompleted: true),
    ], now: now);

    final december = months.last;
    expect(december.total, 2);
    expect(december.completed, 1);

    final november = months[months.length - 2];
    expect(november.total, 1);
    expect(november.completed, 1);
  });

  test('last year\'s December is not counted in this December', () {
    final months = ChallengeMonth.lastMonths([
      challenge(weekStart: DateTime(2025, 12, 1), id: 'old', isCompleted: true),
      challenge(weekStart: DateTime(2026, 12, 1), id: 'new'),
    ], now: now);

    expect(months.last.month, DateTime(2026, 12, 1));
    expect(months.last.total, 1);
    expect(months.last.completed, 0);
  });

  test('anything outside the window is left out, not folded in', () {
    final months = ChallengeMonth.lastMonths([
      challenge(weekStart: DateTime(2026, 5, 1), isCompleted: true),
    ], now: now);

    expect(months.every((m) => m.total == 0), isTrue);
  });

  test('a window that crosses the new year walks back by month', () {
    final months = ChallengeMonth.lastMonths(
      const [],
      now: DateTime(2027, 2, 10),
    );

    expect(months.map((m) => m.month), [
      DateTime(2026, 11, 1),
      DateTime(2026, 12, 1),
      DateTime(2027, 1, 1),
      DateTime(2027, 2, 1),
    ]);
  });

  test('a UTC weekStart is filed in the person\'s own month', () {
    // 1 Dec 00:30 local is 30 Nov in UTC+5. The bar for December is where
    // this week belongs.
    final stored = DateTime(2026, 12, 1, 0, 30).toUtc();

    final months = ChallengeMonth.lastMonths([
      challenge(weekStart: stored, isCompleted: true),
    ], now: now);

    expect(months.last.total, 1);
    expect(months.last.completed, 1);
  });

  test('one month of history is a valid window', () {
    final months = ChallengeMonth.lastMonths(
      [challenge(weekStart: DateTime(2026, 12, 2))],
      months: 1,
      now: now,
    );

    expect(months, hasLength(1));
    expect(months.single.total, 1);
  });
}
