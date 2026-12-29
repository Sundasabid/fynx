import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_dimens.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../domain/entities/transaction.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import '../../bloc/vault/vault_bloc.dart';
import '../../bloc/vault/vault_state.dart';
import 'balance_figures.dart';
import 'widgets/balance_header.dart';
import 'widgets/balance_stats_row.dart';
import 'widgets/cash_flow_chart.dart';
import 'widgets/financial_highlights.dart';
import 'widgets/safe_to_spend_card.dart';
import 'widgets/top_spending_list.dart';

/// What the user has, what is spoken for, and what is left.
class BalancePage extends StatefulWidget {
  const BalancePage({super.key});

  @override
  State<BalancePage> createState() => _BalancePageState();
}

class _BalancePageState extends State<BalancePage> {
  bool _monthOnly = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: BlocBuilder<TransactionBloc, TransactionState>(
          builder: (context, txState) {
            // Every figure on this screen is derived from the transaction
            // window. Built unconditionally, a cold start and a failed
            // request each showed a balance of zero, a flat chart and "No
            // spending recorded" — the same screen an account with no
            // history shows (audit H8).
            if (txState.isLoading && txState.recentTransactions.isEmpty) {
              return const AppLoadingView(label: 'Working out your balance');
            }

            final error = txState.errorMessage;
            if (error != null && txState.recentTransactions.isEmpty) {
              return AppErrorView(
                message: error,
                onRetry: () => context.read<TransactionBloc>().add(
                  const LoadTransactionsRequested(),
                ),
              );
            }

            return _Overview(
              transactions: txState.recentTransactions,
              monthOnly: _monthOnly,
              onRangeChanged: (value) => setState(() => _monthOnly = value),
            );
          },
        ),
      ),
    );
  }
}

/// The screen once there are figures to show.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.transactions,
    required this.monthOnly,
    required this.onRangeChanged,
  });

  final List<TransactionEntity> transactions;
  final bool monthOnly;
  final ValueChanged<bool> onRangeChanged;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VaultBloc, VaultState>(
      // Only the one figure this screen takes from the vaults, so funding a
      // vault rebuilds the balance and nothing reacts to a vault's name
      // changing.
      buildWhen: (previous, current) =>
          previous.totalSavedInVaultsMinor != current.totalSavedInVaultsMinor,
      builder: (context, vaultState) {
        final figures = BalanceFigures.from(
          all: transactions,
          monthOnly: monthOnly,
          now: DateTime.now(),
          lockedInVaultsMinor: vaultState.totalSavedInVaultsMinor,
        );
        final symbol = CurrencyHelper.getSymbol(
          context.select((AuthBloc bloc) => bloc.state.user.currency ?? 'PKR'),
        );

        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          children: [
            BalanceHeader(monthOnly: monthOnly, onChanged: onRangeChanged),
            const SizedBox(height: AppSpacing.xxl),
            SafeToSpendCard(
              balanceMinor: figures.balanceMinor,
              lockedMinor: figures.lockedInVaultsMinor,
              safeMinor: figures.safeToSpendMinor,
              symbol: symbol,
            ),
            const SizedBox(height: AppSpacing.xxl),
            BalanceStatsRow(
              incomeMinor: figures.incomeMinor,
              expenseMinor: figures.expenseMinor,
              symbol: symbol,
            ),
            const SizedBox(height: AppSpacing.xxxl),
            const _SectionHeader('Weekly Cash Flow'),
            const SizedBox(height: AppSpacing.lg),
            CashFlowChart(dailyFlowMinor: figures.dailyFlowMinor),
            const SizedBox(height: AppSpacing.xxxl),
            const _SectionHeader('Top Spending Categories'),
            const SizedBox(height: AppSpacing.lg),
            if (figures.topCategoriesMinor.isEmpty)
              const _NothingSpent()
            else
              // The categories are read here and nowhere else on the screen,
              // so only this list rebuilds when they load.
              BlocBuilder<CategoryBloc, CategoryState>(
                buildWhen: (previous, current) =>
                    previous.categories != current.categories,
                builder: (context, catState) => TopSpendingList(
                  totalsByCategory: figures.topCategoriesMinor,
                  categories: catState.categories,
                  symbol: symbol,
                ),
              ),
            const SizedBox(height: AppSpacing.xxxl),
            const _SectionHeader('Financial Health'),
            const SizedBox(height: AppSpacing.lg),
            FinancialHighlights(
              savingsRate: figures.savingsRate,
              largestExpense: figures.largestExpense,
              symbol: symbol,
            ),
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
    );
  }
}

class _NothingSpent extends StatelessWidget {
  const _NothingSpent();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: Column(
        children: [
          Icon(Icons.shopping_bag_rounded, size: 48, color: theme.dividerColor),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No spending recorded',
            style: TextStyle(
              color: isDark ? Colors.white38 : Colors.black38,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
