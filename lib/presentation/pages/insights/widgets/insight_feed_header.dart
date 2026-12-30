import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../domain/entities/budget.dart';
import '../../../../domain/entities/insight.dart';
import '../../../../domain/entities/transaction.dart';
import '../../../bloc/budget/budget_bloc.dart';
import '../../../bloc/budget/budget_state.dart';
import '../../../bloc/insight/insight_bloc.dart';
import '../../../bloc/insight/insight_event.dart';
import 'coach_note_card.dart';
import 'daily_wisdom_card.dart';
import 'prediction_card.dart';
import 'safe_to_spend_widget.dart';
import 'spending_pulse.dart';
import 'velocity_meter.dart';

/// Everything above the analysis feed on the Insights screen.
class InsightFeedHeader extends StatelessWidget {
  const InsightFeedHeader({
    required this.dailyTip,
    required this.coachNote,
    required this.isAiLoading,
    required this.hasAlerts,
    required this.velocity,
    required this.transactions,
    super.key,
  });

  final String? dailyTip;
  final String? coachNote;
  final bool isAiLoading;
  final bool hasAlerts;

  /// The velocity reading, when the engine has one.
  final InsightEntity? velocity;

  /// The window the month-end prediction is worked out from.
  final List<TransactionEntity> transactions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meter = velocity;

    return Column(
      // ListView stretched its children; a Column must be told to.
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dailyTip != null || isAiLoading) ...[
          DailyWisdomCard(tip: dailyTip, isLoading: isAiLoading),
          const SizedBox(height: 24),
        ],
        _PulseRow(hasAlerts: hasAlerts),
        const SizedBox(height: 24),
        CoachNoteCard(note: coachNote, isLoading: isAiLoading),
        const SizedBox(height: 32),
        if (meter != null) ...[
          VelocityMeter(
            timeRatio: meter.metadata['time_ratio'] as double? ?? 0.5,
            spendRatio: meter.metadata['spend_ratio'] as double? ?? 0.5,
          ),
          const SizedBox(height: 32),
        ],
        PredictionCard(transactions: transactions),
        const SizedBox(height: 16),
        const _SafeToSpend(),
        const SizedBox(height: 32),
        Text(
          'SMART ANALYSIS FEED',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            color: theme.textTheme.bodySmall?.color,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// The one card that needs the budgets, and the only part of the screen that
/// rebuilds when they change.
///
/// The screen used to `context.watch<BudgetBloc>()` at the top of the feed,
/// so every header card and the whole sort were redone whenever any budget
/// moved (audit H36, CLAUDE.md §1).
class _SafeToSpend extends StatelessWidget {
  const _SafeToSpend();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<BudgetBloc, BudgetState, List<BudgetEntity>>(
      selector: (state) => state.budgets,
      builder: (context, budgets) => SafeToSpendWidget(budgets: budgets),
    );
  }
}

/// The "all clear" / "needs attention" line, and the way to clear alerts.
class _PulseRow extends StatelessWidget {
  const _PulseRow({required this.hasAlerts});

  final bool hasAlerts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Expanded and Flexible rather than spaceBetween: at a large system font
    // the status words and the button together are wider than the screen,
    // and each needs a ceiling before its own text will wrap (audit M12).
    return Row(
      children: [
        Expanded(child: SpendingPulse(needsAttention: hasAlerts)),
        if (hasAlerts)
          Flexible(
            child: TextButton(
              onPressed: () => context.read<InsightBloc>().add(
                const ClearAllAlertsRequested(),
              ),
              style: TextButton.styleFrom(
                // A tap target of its own, at least 48 high (CLAUDE.md §11).
                minimumSize: const Size(48, 48),
              ),
              child: Text(
                'Clear Alerts',
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: theme.colorScheme.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
