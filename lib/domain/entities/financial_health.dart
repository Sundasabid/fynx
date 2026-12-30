import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import 'transaction.dart';

/// The Financial Health Score the co-pilot shows, and the three parts it is
/// made of.
///
/// Pure Dart and its own type so the arithmetic can be asserted: it used to
/// sit in `CopilotBloc`, where a mistake in it was invisible — and there was
/// one. The consistency part took "standard deviation" to be half the
/// variance. Variance of amounts in paise is a number in the billions, so
/// `100 - (stdDev / avg * 100)` was always far below zero and clamped to it:
/// thirty per cent of every score, for everyone with more than five
/// expenses, was a flat zero (audit H35).
class FinancialHealth extends Equatable {
  const FinancialHealth._({
    required this.score,
    required this.savings,
    required this.consistency,
    required this.activity,
  });

  /// What an account with nothing recorded scores: neither good nor bad.
  static const int neutralScore = 50;

  /// How many expenses are needed before their spread means anything.
  static const int minimumExpensesForConsistency = 6;

  factory FinancialHealth.from(
    List<TransactionEntity> transactions, {
    DateTime? now,
  }) {
    if (transactions.isEmpty) {
      return const FinancialHealth._(
        score: neutralScore,
        savings: 0,
        consistency: 0,
        activity: 0,
      );
    }

    final today = now ?? DateTime.now();
    final expenseAmountsMinor = <int>[];
    var totalInMinor = 0;
    var totalOutMinor = 0;
    var loggedInLast30 = 0;
    final from = today.subtract(const Duration(days: 30));

    for (final tx in transactions) {
      if (tx.isIncome) {
        totalInMinor += tx.amountMinor;
      } else {
        totalOutMinor += tx.amountMinor;
        expenseAmountsMinor.add(tx.amountMinor);
      }
      if (tx.dateTime.isAfter(from)) loggedInLast30++;
    }

    final savings = _savingsScore(
      inMinor: totalInMinor,
      outMinor: totalOutMinor,
    );
    final consistency = _consistencyScore(expenseAmountsMinor);
    final activity = (loggedInLast30 / 30 * 100).clamp(0.0, 100.0);

    return FinancialHealth._(
      score: (savings * 0.4 + consistency * 0.3 + activity * 0.3).round().clamp(
        0,
        100,
      ),
      savings: savings,
      consistency: consistency,
      activity: activity,
    );
  }

  /// What share of recorded income was not spent.
  static double _savingsScore({required int inMinor, required int outMinor}) {
    if (inMinor <= 0) return 0;
    return ((inMinor - outMinor) / inMinor).clamp(0.0, 1.0) * 100;
  }

  /// How even the expenses are, as 100 minus their coefficient of variation.
  ///
  /// The coefficient — standard deviation over the mean — is a ratio, so it
  /// does not care whether the amounts are in paise or in rupees. That is
  /// what the old `variance * 0.5` broke.
  static double _consistencyScore(List<int> amountsMinor) {
    if (amountsMinor.length < minimumExpensesForConsistency) return 50;

    final mean = amountsMinor.reduce((a, b) => a + b) / amountsMinor.length;
    if (mean <= 0) return 50;

    var squaredGaps = 0.0;
    for (final amount in amountsMinor) {
      final gap = amount - mean;
      squaredGaps += gap * gap;
    }
    final stdDev = math.sqrt(squaredGaps / amountsMinor.length);

    return (100 - (stdDev / mean * 100)).clamp(0.0, 100.0);
  }

  /// 0–100.
  final int score;

  /// Share of recorded income kept, 0–100.
  final double savings;

  /// How even the expenses are, 0–100.
  final double consistency;

  /// How regularly anything is recorded, 0–100.
  final double activity;

  @override
  List<Object?> get props => [score, savings, consistency, activity];
}
