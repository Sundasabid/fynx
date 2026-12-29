import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/insight.dart';
import '../../../domain/entities/transaction.dart';
import '../../bloc/budget/budget_bloc.dart';
import '../../bloc/insight/insight_bloc.dart';
import '../../bloc/insight/insight_event.dart';
import '../../bloc/insight/insight_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import 'widgets/coach_note_card.dart';
import 'widgets/daily_wisdom_card.dart';
import 'widgets/insight_card.dart';
import 'widgets/prediction_card.dart';
import 'widgets/safe_to_spend_widget.dart';
import 'widgets/spending_pulse.dart';
import 'widgets/velocity_meter.dart';

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  @override
  void initState() {
    super.initState();
    _generate();
  }

  void _generate() => context.read<InsightBloc>().add(
    GenerateInsightsRequested(month: DateTime.now()),
  );

  /// Insights are read off the recent window, so a retry has to reload that
  /// window first and then re-run the engine over it.
  void _reloadTransactions() {
    context.read<TransactionBloc>().add(const LoadTransactionsRequested());
    _generate();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Financial Insights',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: const PennyBackButton(),
      ),
      body: BlocBuilder<TransactionBloc, TransactionState>(
        builder: (context, txState) {
          if (txState.isLoading && txState.recentTransactions.isEmpty) {
            return const AppLoadingView(label: 'Working out your insights');
          }

          // An empty window and a failed window look the same from here, so
          // the failure is checked first: the screen used to tell the user
          // they had no transactions when the request had simply failed
          // (audit H8).
          final txError = txState.errorMessage;
          if (txError != null && txState.recentTransactions.isEmpty) {
            return AppErrorView(message: txError, onRetry: _reloadTransactions);
          }

          if (txState.recentTransactions.isEmpty) {
            return const AppEmptyView(
              icon: Icons.query_stats_rounded,
              title: 'No trends to analyze yet!',
              message:
                  'Add some expenses manually or scan receipts and Fynx will '
                  'start building your profile.',
            );
          }

          return BlocBuilder<InsightBloc, InsightState>(
            builder: (context, state) {
              return switch (state) {
                InsightError(:final message) => AppErrorView(
                  message: message,
                  onRetry: _generate,
                ),
                InsightLoaded() => _InsightFeed(
                  state: state,
                  transactions: txState.recentTransactions,
                  onAction: _handleInsightAction,
                ),
                // Initial and Loading both mean "no result yet". There is no
                // fourth case, so there is no blank screen to fall through
                // to (CLAUDE.md §3).
                _ => const AppLoadingView(label: 'Working out your insights'),
              };
            },
          );
        },
      ),
    );
  }

  void _handleInsightAction(BuildContext context, InsightEntity insight) {
    switch (insight.actionType) {
      case InsightActionType.setBudget:
        // This used to show a toast reading "Navigating to Budget
        // settings..." and go nowhere.
        context.push(Routes.budgets);
      case InsightActionType.viewHistory:
        Navigator.pop(context); // Back to the dashboard.
      default:
        break;
    }
  }
}

/// Everything the screen shows once the engine has an answer.
class _InsightFeed extends StatelessWidget {
  const _InsightFeed({
    required this.state,
    required this.transactions,
    required this.onAction,
  });

  final InsightLoaded state;
  final List<TransactionEntity> transactions;
  final void Function(BuildContext, InsightEntity) onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final budgets = context.watch<BudgetBloc>().state.budgets;
    final allInsights = state.visibleInsights;

    final velocity = allInsights
        .where((i) => i.type == InsightType.velocity)
        .firstOrNull;

    // One list of everything but the velocity meter, worst first.
    final displayInsights =
        allInsights.where((i) => i.type != InsightType.velocity).toList()
          ..sort((a, b) {
            if (a.priority == InsightPriority.high &&
                b.priority != InsightPriority.high) {
              return -1;
            }
            if (a.priority != InsightPriority.high &&
                b.priority == InsightPriority.high) {
              return 1;
            }
            return b.createdAt.compareTo(a.createdAt);
          });

    final hasAlerts = displayInsights.any(
      (i) => i.priority == InsightPriority.high,
    );

    // Header cards plus a built feed, so insight cards are created as they
    // scroll into view (audit H6).
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              // ListView stretched its children; a Column must be told to.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.dailyTip != null || state.isAiLoading) ...[
                  DailyWisdomCard(
                    tip: state.dailyTip,
                    isLoading: state.isAiLoading,
                  ),
                  const SizedBox(height: 24),
                ],
                // Expanded and Flexible rather than spaceBetween: at a
                // large system font the status words and the button together
                // are wider than the screen, and each needs a ceiling before
                // its own text will wrap (audit M12).
                Row(
                  children: [
                    Expanded(child: SpendingPulse(needsAttention: hasAlerts)),
                    if (hasAlerts)
                      Flexible(
                        child: TextButton(
                          onPressed: () => context.read<InsightBloc>().add(
                            const ClearAllAlertsRequested(),
                          ),
                          style: TextButton.styleFrom(
                            // A tap target of its own, at least 48 high
                            // (CLAUDE.md §11).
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
                ),
                const SizedBox(height: 24),
                CoachNoteCard(
                  note: state.aiCoachNote,
                  isLoading: state.isAiLoading,
                ),
                const SizedBox(height: 32),
                if (velocity != null) ...[
                  VelocityMeter(
                    timeRatio:
                        velocity.metadata['time_ratio'] as double? ?? 0.5,
                    spendRatio:
                        velocity.metadata['spend_ratio'] as double? ?? 0.5,
                  ),
                  const SizedBox(height: 32),
                ],
                PredictionCard(transactions: transactions),
                const SizedBox(height: 16),
                SafeToSpendWidget(budgets: budgets),
                const SizedBox(height: 32),
                Text(
                  'SMART ANALYSIS FEED',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
          sliver: displayInsights.isEmpty
              ? const SliverToBoxAdapter(child: _NothingToFlag())
              : SliverList.builder(
                  itemCount: displayInsights.length,
                  itemBuilder: (context, index) {
                    final insight = displayInsights[index];
                    return KeyedSubtree(
                      key: ValueKey<String>(insight.id),
                      child: InsightCard(
                        insight: insight,
                        onDismiss: () => context.read<InsightBloc>().add(
                          DismissInsightRequested(insightId: insight.id),
                        ),
                        onAction: () => onAction(context, insight),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// The feed is empty, which here is good news rather than a missing result.
///
/// Not [AppEmptyView]: this sits inside the screen's own CustomScrollView,
/// and AppEmptyView is a scroll view itself.
class _NothingToFlag extends StatelessWidget {
  const _NothingToFlag();

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.color;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          children: [
            Icon(Icons.check_circle_outline_rounded, size: 48, color: muted),
            const SizedBox(height: 16),
            Text(
              'All Clear!',
              style: TextStyle(fontWeight: FontWeight.w600, color: muted),
            ),
            Text(
              'No new analysis items at the moment.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
