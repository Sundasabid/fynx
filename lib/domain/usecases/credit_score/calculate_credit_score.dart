import 'dart:math' as math;

import '../../entities/budget.dart';
import '../../entities/credit_score.dart';
import '../../entities/debt.dart';
import '../../entities/transaction.dart';

/// Pure, deterministic Credit Score calculator.
///
/// Every factor is derived only from data Penny already has (transactions,
/// budgets, debts, vault totals) — nothing is fabricated. A factor is marked
/// [CreditFactor.insufficientData] instead of being defaulted to a guessed
/// number whenever the underlying signal doesn't exist yet, so the overall
/// score never silently rewards or punishes a data gap.
///
/// Runs on the calling isolate on purpose. Audit M8 grouped this with the
/// insight engine and the PDF export as heavy UI-thread work, but measured
/// against a full 200-transaction window it takes about 4 ms in the Dart VM,
/// and less than that in an AOT release build — under a frame, and less than
/// spawning an isolate and copying the four lists into it would cost. Moving
/// it would make the app slower and the code harder to read. If the window
/// ever stops being bounded, measure again before assuming that still holds.
class CreditScoreCalculator {
  CreditScoreCalculator._();

  static const int monthsWindow = 6;

  // Nominal weights (sum to 1.0). Redistributed proportionally across
  // whichever factors actually have data — see [_combine].
  static const double _wIncome = 0.25;
  static const double _wSpending = 0.20;
  static const double _wSavings = 0.20;
  static const double _wBills = 0.20;
  static const double _wDebt = 0.15;

  static CreditScoreEntity calculate({
    required List<TransactionEntity> transactions,
    required List<BudgetEntity> budgets,
    required List<DebtEntity> debts,
    required int totalSavedInVaultsMinor,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final windowStart = DateTime(today.year, today.month - monthsWindow + 1, 1);

    final incomeTx = transactions
        .where((t) => t.isIncome && !t.dateTime.isBefore(windowStart))
        .toList();
    final expenseTx = transactions
        .where((t) => !t.isIncome && !t.dateTime.isBefore(windowStart))
        .toList();
    final totalIncomeWindowMinor = incomeTx.fold(
      0,
      (s, t) => s + t.amountMinor,
    );
    final totalExpenseWindowMinor = expenseTx.fold(
      0,
      (s, t) => s + t.amountMinor,
    );

    final incomeFactor = _incomeRegularity(
      incomeTx,
      today,
      totalIncomeWindowMinor,
    );
    final spendingFactor = _spendingDiscipline(
      budgets,
      totalIncomeWindowMinor,
      totalExpenseWindowMinor,
    );
    final savingsFactor = _savingsRate(transactions, totalSavedInVaultsMinor);
    final billsFactor = _billReliability(transactions);
    final debtFactor = _debtExposure(debts, totalIncomeWindowMinor);

    final factors = [
      incomeFactor,
      spendingFactor,
      savingsFactor,
      billsFactor,
      debtFactor,
    ];
    return _combine(factors, today);
  }

  static CreditScoreEntity _combine(
    List<CreditFactor> factors,
    DateTime today,
  ) {
    final available = factors.where((f) => !f.insufficientData).toList();
    // Require signal from at least 3 of the 5 factors before showing a score
    // — a 1-2 factor score would overweight whichever data happens to exist.
    final hasEnoughData = available.length >= 3;

    int overallScore = 0;
    if (hasEnoughData) {
      final totalWeight = available.fold(0.0, (s, f) => s + f.weight);
      final weightedSum = available.fold(
        0.0,
        (s, f) => s + f.score! * f.weight,
      );
      overallScore = (weightedSum / totalWeight).round().clamp(0, 100);
    }

    return CreditScoreEntity(
      overallScore: overallScore,
      hasEnoughData: hasEnoughData,
      factors: factors,
      calculatedAt: today,
    );
  }

  // ---------------------------------------------------------------------
  // 1. Income Regularity — coverage (does income show up monthly?) blended
  //    with amount stability (coefficient of variation across months).
  // ---------------------------------------------------------------------
  static CreditFactor _incomeRegularity(
    List<TransactionEntity> incomeTx,
    DateTime today,
    int totalIncomeWindowMinor,
  ) {
    final monthlyTotals = <String, int>{};
    for (final tx in incomeTx) {
      final key = _monthKey(tx.dateTime);
      monthlyTotals[key] = (monthlyTotals[key] ?? 0) + tx.amountMinor;
    }

    final monthKeys = List.generate(
      monthsWindow,
      (i) => _monthKey(DateTime(today.year, today.month - i)),
    );
    final monthlyValues = monthKeys.map((k) => monthlyTotals[k] ?? 0).toList();
    final monthsWithIncome = monthlyValues.where((v) => v > 0).length;

    if (monthsWithIncome == 0) {
      return const CreditFactor(
        type: CreditFactorType.incomeRegularity,
        label: 'Income Regularity',
        weight: _wIncome,
        score: null,
        insufficientData: true,
        insight:
            'No income activity detected yet — add a few salary or business credits to unlock this factor.',
      );
    }

    final nonZero = monthlyValues.where((v) => v > 0).toList();
    double stabilityScore;
    if (nonZero.length >= 2) {
      final mean = nonZero.reduce((a, b) => a + b) / nonZero.length;
      final variance =
          nonZero.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
          nonZero.length;
      final cv = mean > 0 ? math.sqrt(variance) / mean : 1.0;
      stabilityScore = (1 - cv.clamp(0.0, 1.0)) * 100;
    } else {
      stabilityScore = 50; // single data point — neutral, can't judge stability
    }

    final coverage = monthsWithIncome / monthsWindow;
    final score = ((coverage * 0.6 + (stabilityScore / 100) * 0.4) * 100)
        .round()
        .clamp(0, 100);

    return CreditFactor(
      type: CreditFactorType.incomeRegularity,
      label: 'Income Regularity',
      weight: _wIncome,
      score: score,
      insight:
          'Income logged in $monthsWithIncome of the last $monthsWindow months'
          '${nonZero.length >= 2 ? ', amounts are ${stabilityScore >= 70 ? 'consistent' : 'variable'}' : ''}.',
    );
  }

  // ---------------------------------------------------------------------
  // 2. Spending Discipline — % of active budgets kept, blended with the
  //    overall expense-to-income ratio when budgets exist; falls back to
  //    the ratio alone when the user hasn't set budgets.
  // ---------------------------------------------------------------------
  static CreditFactor _spendingDiscipline(
    List<BudgetEntity> budgets,
    int totalIncomeWindowMinor,
    int totalExpenseWindowMinor,
  ) {
    final activeBudgets = budgets.where((b) => b.limitMinor > 0).toList();
    double? budgetAdherence;
    if (activeBudgets.isNotEmpty) {
      final notExceeded = activeBudgets.where((b) => !b.isExceeded).length;
      budgetAdherence = notExceeded / activeBudgets.length * 100;
    }

    double? ratioScore;
    double? ratio;
    if (totalIncomeWindowMinor > 0) {
      ratio = totalExpenseWindowMinor / totalIncomeWindowMinor;
      ratioScore = ((1.2 - ratio) / (1.2 - 0.5) * 100).clamp(0.0, 100.0);
    }

    if (budgetAdherence == null && ratioScore == null) {
      return const CreditFactor(
        type: CreditFactorType.spendingDiscipline,
        label: 'Spending Discipline',
        weight: _wSpending,
        score: null,
        insufficientData: true,
        insight:
            'Log a few months of income and expenses to unlock this factor.',
      );
    }

    final double combined;
    if (budgetAdherence != null && ratioScore != null) {
      combined = budgetAdherence * 0.7 + ratioScore * 0.3;
    } else {
      combined = budgetAdherence ?? ratioScore!;
    }
    final score = combined.round().clamp(0, 100);

    final insight = activeBudgets.isNotEmpty
        ? 'Within budget on ${activeBudgets.where((b) => !b.isExceeded).length} of ${activeBudgets.length} categories this period.'
        : ratio != null
        ? 'Spending ${(ratio * 100).round()}% of income over the last $monthsWindow months.'
        : 'Not enough data yet.';

    return CreditFactor(
      type: CreditFactorType.spendingDiscipline,
      label: 'Spending Discipline',
      weight: _wSpending,
      score: score,
      insight: insight,
    );
  }

  // ---------------------------------------------------------------------
  // 3. Savings Rate — total saved across Vaults as a share of all-time
  //    income. 20%+ saved is treated as full marks (a common personal-
  //    finance benchmark), scaled linearly below that.
  // ---------------------------------------------------------------------
  static CreditFactor _savingsRate(
    List<TransactionEntity> allTransactions,
    int totalSavedInVaultsMinor,
  ) {
    final allTimeIncomeMinor = allTransactions
        .where((t) => t.isIncome)
        .fold(0, (s, t) => s + t.amountMinor);

    if (allTimeIncomeMinor <= 0) {
      return const CreditFactor(
        type: CreditFactorType.savingsRate,
        label: 'Savings Rate',
        weight: _wSavings,
        score: null,
        insufficientData: true,
        insight:
            'No income on record yet, so a savings rate can\'t be measured.',
      );
    }

    final ratio = totalSavedInVaultsMinor / allTimeIncomeMinor;
    final score = (ratio / 0.20 * 100).clamp(0.0, 100.0).round();

    return CreditFactor(
      type: CreditFactorType.savingsRate,
      label: 'Savings Rate',
      weight: _wSavings,
      score: score,
      insight:
          'You\'ve saved ${(ratio * 100).clamp(0, 999).round()}% of your all-time income into Vaults.',
    );
  }

  // ---------------------------------------------------------------------
  // 4. Bill Payment Reliability — for merchants that recur 3+ times,
  //    how regular is the gap between occurrences? Low variance in the
  //    interval reads as "paid on a predictable cadence".
  // ---------------------------------------------------------------------
  static CreditFactor _billReliability(
    List<TransactionEntity> allTransactions,
  ) {
    final byMerchant = <String, List<DateTime>>{};
    for (final t in allTransactions) {
      if (t.isIncome) continue;
      final key = t.merchant.toLowerCase().trim();
      if (key.isEmpty || key == 'unknown') continue;
      byMerchant.putIfAbsent(key, () => []).add(t.dateTime);
    }

    final recurring = byMerchant.entries
        .where((e) => e.value.length >= 3)
        .toList();
    if (recurring.isEmpty) {
      return const CreditFactor(
        type: CreditFactorType.billReliability,
        label: 'Bill Payments',
        weight: _wBills,
        score: null,
        insufficientData: true,
        insight:
            'No recurring bills detected yet — this fills in once a merchant repeats 3+ times.',
      );
    }

    double weightedSum = 0;
    int weightTotal = 0;
    for (final entry in recurring) {
      final dates = entry.value..sort();
      final gaps = <double>[
        for (int i = 1; i < dates.length; i++)
          dates[i].difference(dates[i - 1]).inHours / 24.0,
      ];
      if (gaps.isEmpty) continue;
      final meanGap = gaps.reduce((a, b) => a + b) / gaps.length;
      final variance =
          gaps
              .map((g) => (g - meanGap) * (g - meanGap))
              .reduce((a, b) => a + b) /
          gaps.length;
      final cv = meanGap > 0 ? math.sqrt(variance) / meanGap : 1.0;
      final reliability = (1 - cv.clamp(0.0, 1.0)) * 100;
      final weight = dates.length;
      weightedSum += reliability * weight;
      weightTotal += weight;
    }

    if (weightTotal == 0) {
      return const CreditFactor(
        type: CreditFactorType.billReliability,
        label: 'Bill Payments',
        weight: _wBills,
        score: null,
        insufficientData: true,
        insight:
            'No recurring bills detected yet — this fills in once a merchant repeats 3+ times.',
      );
    }

    final score = (weightedSum / weightTotal).round().clamp(0, 100);
    return CreditFactor(
      type: CreditFactorType.billReliability,
      label: 'Bill Payments',
      weight: _wBills,
      score: score,
      insight:
          'Tracking ${recurring.length} recurring bill${recurring.length == 1 ? '' : 's'} paid on a ${score >= 70 ? 'predictable' : 'irregular'} cadence.',
    );
  }

  // ---------------------------------------------------------------------
  // 5. Debt Exposure — outstanding *borrowed* (unsettled) amounts against
  //    the same 6-month income window. No debts on record is a genuine,
  //    meaningful "no exposure" signal for this manually-tracked ledger —
  //    not a data gap — so it scores 100 rather than being marked
  //    insufficient.
  // ---------------------------------------------------------------------
  static CreditFactor _debtExposure(
    List<DebtEntity> debts,
    int totalIncomeWindowMinor,
  ) {
    final totalBorrowedMinor = debts
        .where((d) => d.type == DebtType.borrowed && !d.isSettled)
        .fold(0, (s, d) => s + d.amountMinor);

    if (totalBorrowedMinor <= 0) {
      return const CreditFactor(
        type: CreditFactorType.debtExposure,
        label: 'Debt Exposure',
        weight: _wDebt,
        score: 100,
        insight: 'No outstanding borrowed debt on record.',
      );
    }

    if (totalIncomeWindowMinor <= 0) {
      return CreditFactor(
        type: CreditFactorType.debtExposure,
        label: 'Debt Exposure',
        weight: _wDebt,
        score: 0,
        insight:
            'Outstanding borrowed debt with no visible income to offset it.',
      );
    }

    final dti = totalBorrowedMinor / totalIncomeWindowMinor;
    final score = ((0.5 - dti) / 0.5 * 100).clamp(0.0, 100.0).round();
    return CreditFactor(
      type: CreditFactorType.debtExposure,
      label: 'Debt Exposure',
      weight: _wDebt,
      score: score,
      insight:
          'Outstanding debt is ${(dti * 100).round()}% of your income over the last $monthsWindow months.',
    );
  }

  static String _monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
