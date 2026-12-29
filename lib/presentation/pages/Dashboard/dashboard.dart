import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/widgets/cards/total_spend_card.dart';
import '../../../core/widgets/charts/spending_heatmap.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../domain/entities/transaction.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import 'widgets/chat_fab.dart';
import 'widgets/dashboard_header.dart';
import 'widgets/quick_actions_row.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Outside the BlocBuilder on purpose: none of the header
              // depends on the transaction window, so it stays on screen
              // while that window loads and after it fails (audit H8).
              const DashboardHeader(),
              const SizedBox(height: 28),
              BlocBuilder<TransactionBloc, TransactionState>(
                builder: (context, state) => _Body(state: state),
              ),
            ],
          ),
        ),
        Positioned(
          right: 18,
          bottom: 110, // Above the bottom nav.
          child: ChatFab(onTap: () => context.push(Routes.chat)),
        ),
      ],
    );
  }
}

/// Everything under the greeting: a loader, a failure, or the figures.
///
/// The spend card and the heatmap both read the recent window. Before this,
/// they were built whatever the state was, so a cold start and a failed load
/// each showed a confident zero and an empty heatmap — the same thing an
/// account with no spending shows (audit H8).
class _Body extends StatelessWidget {
  const _Body({required this.state});

  final TransactionState state;

  @override
  Widget build(BuildContext context) {
    final transactions = state.recentTransactions;

    if (state.isLoading && transactions.isEmpty) {
      // Sized, because this sits in a Column inside a scroll view, where a
      // centred spinner has no height of its own to centre in.
      return const SizedBox(
        height: 220,
        child: AppLoadingView(label: 'Loading your spending'),
      );
    }

    final error = state.errorMessage;
    if (error != null && transactions.isEmpty) {
      return SizedBox(
        height: 260,
        child: AppErrorView(
          message: error,
          onRetry: () => context.read<TransactionBloc>().add(
            const LoadTransactionsRequested(),
          ),
        ),
      );
    }

    return _Figures(transactions: transactions);
  }
}

class _Figures extends StatelessWidget {
  const _Figures({required this.transactions});

  final List<TransactionEntity> transactions;

  @override
  Widget build(BuildContext context) {
    final currency = context.select<AuthBloc, String?>(
      (bloc) => bloc.state.user.currency,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 800),
          tween: Tween(begin: 0.0, end: 1.0),
          curve: Curves.easeOutBack,
          builder: (context, value, child) => Opacity(
            opacity: value.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(0, 40 * (1 - value)),
              child: child,
            ),
          ),
          child: TotalSpendCard(
            transactions: transactions,
            symbol: CurrencyHelper.getSymbol(currency),
          ),
        ),
        const SizedBox(height: 32),
        Text(
          'Quick Actions',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 18),
        const QuickActionsRow(),
        const SizedBox(height: 32),
        SpendingHeatmap(
          transactions: transactions,
          title: 'Spending Intensity',
        ),
      ],
    );
  }
}
