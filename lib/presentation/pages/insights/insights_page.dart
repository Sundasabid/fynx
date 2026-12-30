import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/insight.dart';
import '../../../domain/entities/transaction.dart';
import '../../bloc/insight/insight_bloc.dart';
import '../../bloc/insight/insight_event.dart';
import '../../bloc/insight/insight_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import 'widgets/insight_card.dart';
import 'widgets/insight_feed_header.dart';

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
    // Header cards plus a built feed, so insight cards are created as they
    // scroll into view (audit H6). The ordering is a getter on the state,
    // not a sort in here.
    final feed = state.feed;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 0),
          sliver: SliverToBoxAdapter(
            child: InsightFeedHeader(
              dailyTip: state.dailyTip,
              coachNote: state.aiCoachNote,
              isAiLoading: state.isAiLoading,
              hasAlerts: state.hasAlerts,
              velocity: state.velocity,
              transactions: transactions,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 40),
          sliver: feed.isEmpty
              ? const SliverToBoxAdapter(child: _NothingToFlag())
              : SliverList.builder(
                  itemCount: feed.length,
                  itemBuilder: (context, index) {
                    final insight = feed[index];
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
