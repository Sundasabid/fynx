import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/themes/app_colors.dart';
import '../../../core/utils/dashboard_aggregations.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/transaction_event.dart';
import '../../bloc/transaction_state.dart';
import '../../../core/widgets/transaction_item.dart';
import 'widgets/income_total_card.dart';

import '../../bloc/auth/auth_bloc.dart';
import '../../../core/utils/currency_helper.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';

class IncomeOverviewPage extends StatefulWidget {
  const IncomeOverviewPage({super.key});

  @override
  State<IncomeOverviewPage> createState() => _IncomeOverviewPageState();
}

class _IncomeOverviewPageState extends State<IncomeOverviewPage> {
  bool _isAllTime = false;
  DateTime _selectedMonth = DateTime.now();

  void _previousMonth() {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month - 1,
        1,
      );
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + 1,
        1,
      );
    });
  }

  void _toggleRange() => setState(() => _isAllTime = !_isAllTime);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final userCurrency = context.select(
      (AuthBloc bloc) => bloc.state.user.currency ?? 'PKR',
    );
    final symbol = CurrencyHelper.getSymbol(userCurrency);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: BlocBuilder<TransactionBloc, TransactionState>(
          builder: (context, state) {
            // Loading and failure used to fall through to the data layout,
            // which then showed every total as zero (audit H8).
            if (state.isLoading && state.recentTransactions.isEmpty) {
              return const AppLoadingView(label: 'Loading income');
            }

            final error = state.errorMessage;
            if (error != null && state.recentTransactions.isEmpty) {
              return AppErrorView(
                message: error,
                onRetry: () => context.read<TransactionBloc>().add(
                  const LoadTransactionsRequested(),
                ),
              );
            }

            final tx = state.recentTransactions;
            final incomeList = tx.where((t) => t.isIncome).toList();
            incomeList.sort((a, b) => b.dateTime.compareTo(a.dateTime));

            var totalIncomeMinor = 0;
            double pct = 0;

            if (_isAllTime) {
              totalIncomeMinor = allTimeTotalIncomeMinor(transactions: tx);
              pct = 0;
            } else {
              totalIncomeMinor = monthTotalIncomeMinor(
                month: _selectedMonth,
                transactions: tx,
              );
              pct = percentChangeMonthToMonthIncome(
                currentMonth: _selectedMonth,
                transactions: tx,
              );
            }

            // Summary header plus a built list: income rows are created as
            // they scroll into view (audit H6).
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      // ListView stretched its children; a Column must be
                      // told to.
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const PennyBackButton(),
                            // Expanded, not two Spacers around a bare Text:
                            // the Text took its full single-line width and ran
                            // off the right at a large system font (audit
                            // M12).
                            Expanded(
                              child: Text(
                                'Income Overview',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            // Balances the back button, so the title sits in
                            // the middle of the row rather than of what is
                            // left of it.
                            const SizedBox(width: 44),
                          ],
                        ),
                        const SizedBox(height: 24),

                        IncomeTotalCard(
                          totalIncomeMinor: totalIncomeMinor,
                          symbol: symbol,
                          isAllTime: _isAllTime,
                          selectedMonth: _selectedMonth,
                          percentChange: pct,
                          onPreviousMonth: _previousMonth,
                          onNextMonth: _nextMonth,
                          onToggleRange: _toggleRange,
                        ),

                        const SizedBox(height: 32),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Income History',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                context.push(Routes.addIncome);
                              },
                              child: const Text('Add New'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                if (incomeList.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    sliver: SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Column(
                            children: [
                              Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 64,
                                color: theme.dividerColor,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No income recorded yet.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: isDark
                                      ? AppColors.textOnDarkMuted
                                      : AppColors.textOnLightMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    sliver: SliverList.builder(
                      itemCount: incomeList.length,
                      itemBuilder: (context, index) {
                        final income = incomeList[index];
                        return Padding(
                          key: ValueKey<String>(income.id),
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TransactionItem(tx: income),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          context.push(Routes.addIncome);
        },
        backgroundColor: AppColors.neon,
        foregroundColor: Colors.white,
        label: const Text(
          'Add Income',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        icon: const Icon(Icons.add_rounded),
      ),
    );
  }
}
