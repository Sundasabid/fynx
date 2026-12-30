part of '../insight_engine.dart';

/// The insights that rest on the whole window the engine was handed.
///
/// Every one of these used to be told as a lifetime fact. The engine is given
/// a bounded recent window — ninety days, capped at 200 rows — so "all income
/// tracked in Fynx", "your funds will last until the 14th" and "you have
/// officially saved over 50,000" were all claims the data could not support
/// (audit H33). They now say which window they measured, and the two that
/// talked about money held rather than money moved say what they really are:
/// the surplus of recorded income over recorded spending.
extension _WindowInsights on InsightEngine {
  /// Recorded income minus recorded spending, over the window. Minor units.
  ({int inMinor, int outMinor}) get _windowFlows {
    var inMinor = 0;
    var outMinor = 0;
    for (final tx in transactions) {
      if (tx.isIncome) {
        inMinor += tx.amountMinor;
      } else {
        outMinor += tx.amountMinor;
      }
    }
    return (inMinor: inMinor, outMinor: outMinor);
  }

  /// What share of the window's income was kept.
  List<InsightEntity> _calculateSavingsRate() {
    final flows = _windowFlows;
    if (flows.inMinor <= 0 || flows.outMinor <= 0) return const [];

    final rate = ((flows.inMinor - flows.outMinor) / flows.inMinor * 100).clamp(
      0.0,
      100.0,
    );

    return [
      InsightEntity(
        id: 'window_savings_rate',
        title: 'Savings Rate',
        description:
            'You kept ${rate.toStringAsFixed(1)}% of the income you recorded '
            'over $_windowPhrase.',
        type: InsightType.tip,
        impact: InsightImpact.positive,
        priority: InsightPriority.low,
        createdAt: DateTime.now(),
        metadata: {'rate': rate, 'window_days': windowDays},
      ),
    ];
  }

  /// How long the window's surplus would cover at the recent daily rate.
  ///
  /// It used to call the surplus "your funds" and name the day they would run
  /// out. Fynx does not know what anyone holds — it has no account balance,
  /// only what has been recorded — so the sentence now says what it measured.
  InsightEntity? _calculateRunway() {
    final flows = _windowFlows;
    final surplusMinor = flows.inMinor - flows.outMinor;
    if (surplusMinor <= 0) return null;

    final daily = _recentDailySpend();
    if (daily == null) return null;

    final daysRemaining = surplusMinor ~/ daily.perDayMinor;
    if (daysRemaining >= 60) return null;

    final runoutDate = DateTime.now().add(Duration(days: daysRemaining));
    final year = runoutDate.year != DateTime.now().year
        ? ' ${runoutDate.year}'
        : '';

    return InsightEntity(
      id: 'runway_prediction',
      title: 'Spending Runway',
      description:
          'Over $_windowPhrase you recorded ${_money(surplusMinor)} more '
          'coming in than going out. At ${_money(daily.perDayMinor)} a day, '
          'that surplus covers about $daysRemaining more '
          '${daysRemaining == 1 ? 'day' : 'days'} — to '
          '${runoutDate.day} ${_monthName(runoutDate)}$year.',
      type: InsightType.projection,
      impact: daysRemaining < 15
          ? InsightImpact.warning
          : InsightImpact.neutral,
      priority: daysRemaining < 15
          ? InsightPriority.high
          : InsightPriority.medium,
      createdAt: DateTime.now(),
      metadata: {
        'days': daysRemaining,
        'date': runoutDate.toIso8601String(),
        'surplus_minor': surplusMinor,
      },
    );
  }

  /// Mean daily spend over the last 30 days, divided by the days the records
  /// actually cover.
  ///
  /// It used to divide by 30 whatever the account held, so five days of
  /// records read as a sixth of the real daily rate and the runway came out
  /// six times too long (audit H33).
  ({int perDayMinor, int daysCovered})? _recentDailySpend() {
    final now = DateTime.now();
    final from = now.subtract(const Duration(days: 30));

    var totalMinor = 0;
    DateTime? earliest;
    for (final tx in transactions) {
      if (tx.isIncome || !tx.dateTime.isAfter(from)) continue;
      totalMinor += tx.amountMinor;
      if (earliest == null || tx.dateTime.isBefore(earliest)) {
        earliest = tx.dateTime;
      }
    }

    if (totalMinor <= 0 || earliest == null) return null;

    final daysCovered = now.difference(earliest).inDays.clamp(1, 30);
    final perDayMinor = totalMinor ~/ daysCovered;
    if (perDayMinor <= 0) return null;

    return (perDayMinor: perDayMinor, daysCovered: daysCovered);
  }

  /// A word when the window's surplus passes a round figure.
  ///
  /// The ladder is in whole major units and so reads differently in a
  /// currency other than the rupee — 5,000 dollars is not 5,000 rupees. What
  /// the ladder should be per currency is a product decision, recorded in
  /// AUDIT_REPORT.md rather than guessed at here.
  List<InsightEntity> _checkMilestones() {
    final flows = _windowFlows;
    final surplusMinor = flows.inMinor - flows.outMinor;
    if (surplusMinor <= 0) return const [];

    const targetsMinor = [
      5000 * Money.minorUnitsPerMajor,
      10000 * Money.minorUnitsPerMajor,
      25000 * Money.minorUnitsPerMajor,
      50000 * Money.minorUnitsPerMajor,
      100000 * Money.minorUnitsPerMajor,
    ];
    const windowMinor = 5000 * Money.minorUnitsPerMajor;

    for (final targetMinor in targetsMinor.reversed) {
      if (surplusMinor < targetMinor ||
          surplusMinor >= targetMinor + windowMinor) {
        continue;
      }

      return [
        InsightEntity(
          id: 'milestone_${targetMinor ~/ Money.minorUnitsPerMajor}',
          title:
              'You are ahead by '
              '${_money(targetMinor, showDecimals: false)}',
          description:
              'Across $_windowPhrase you have recorded over '
              '${_money(targetMinor, showDecimals: false)} more coming in '
              'than going out. Keep it up.',
          type: InsightType.tip,
          impact: InsightImpact.positive,
          priority: InsightPriority.high,
          createdAt: DateTime.now(),
          metadata: {'target_minor': targetMinor},
        ),
      ];
    }
    return const [];
  }
}
