import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../bloc/debt/debt_bloc.dart';
import '../../bloc/debt/debt_event.dart';
import '../../bloc/debt/debt_state.dart';
import '../../../domain/entities/debt.dart';
import '../../../core/utils/communication_helper.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../core/widgets/penny_outline_button.dart';
import '../../../config/themes/app_dimens.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/core/money/money.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/utils/local_dates.dart';

class DebtOverviewPage extends StatefulWidget {
  const DebtOverviewPage({super.key});

  @override
  State<DebtOverviewPage> createState() => _DebtOverviewPageState();
}

class _DebtOverviewPageState extends State<DebtOverviewPage> {
  @override
  void initState() {
    super.initState();
    // Once, not on every rebuild: this used to sit in build() as
    // `context.read<DebtBloc>()..add(...)`, so every theme change, every
    // keyboard open and every emit re-fetched the whole list (CLAUDE.md §1,
    // "avoid duplicate API calls").
    _load();
  }

  void _load() => context.read<DebtBloc>().add(LoadDebtsRequested());

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return BlocProvider.value(
      value: context.read<DebtBloc>(),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          title: Text(
            "DEBTS & LENDING",
            style: TextStyle(
              letterSpacing: 2,
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          centerTitle: true,
          leading: const PennyBackButton(),
        ),
        body: BlocBuilder<DebtBloc, DebtState>(
          builder: (context, state) {
            // The screen owes the user all four states, not only the rows
            // (audit H8). A failure keeps whatever was already on screen
            // rather than blanking it, so a failed refresh does not lose the
            // list the user was reading.
            if (state.isLoading && state.debts.isEmpty) {
              return const AppLoadingView(label: 'Loading debts');
            }

            final error = state.errorMessage;
            if (error != null && state.debts.isEmpty) {
              return AppErrorView(message: error, onRetry: _load);
            }

            final lended = state.debts
                .where((d) => d.type == DebtType.lended && !d.isSettled)
                .toList();
            final borrowed = state.debts
                .where((d) => d.type == DebtType.borrowed && !d.isSettled)
                .toList();

            final totalLendedMinor = lended.fold(
              0,
              (total, item) => total + item.amountMinor,
            );
            final totalBorrowedMinor = borrowed.fold(
              0,
              (total, item) => total + item.amountMinor,
            );

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Row(
                      children: [
                        _buildSummaryCard(
                          "LENDED",
                          totalLendedMinor,
                          AppColors.neon,
                          isDark,
                        ),
                        const SizedBox(width: 12),
                        _buildSummaryCard(
                          "BORROWED",
                          totalBorrowedMinor,
                          Colors.orangeAccent,
                          isDark,
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Flexible on both: at a large system font these
                        // two labels together are wider than a phone
                        // (audit M12/M13).
                        Flexible(
                          child: Text(
                            "ACTIVE DEBTS",
                            style: TextStyle(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.38),
                              fontSize: 12,
                              letterSpacing: 2,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(
                          child: Text(
                            "${lended.length + borrowed.length} Items",
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: (isDark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.24),
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (state.debts.isEmpty)
                  _buildEmptyState()
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final debt = state.debts[index];
                      if (debt.isSettled) return const SizedBox.shrink();
                      return _buildDebtItem(context, debt, isDark);
                    }, childCount: state.debts.length),
                  ),
                const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
              ],
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push(Routes.addDebt),
          backgroundColor: AppColors.neon,
          foregroundColor: Colors.black,
          icon: const Icon(Icons.add, fontWeight: FontWeight.w900),
          label: const Text(
            "ADD ENTRY",
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    String label,
    int amountMinor,
    Color color,
    bool isDark,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: color.withValues(alpha: 0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: color.withValues(alpha: 0.6),
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              Money.format(amountMinor, showDecimals: false),
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black87,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDebtItem(BuildContext context, DebtEntity debt, bool isDark) {
    final isLended = debt.type == DebtType.lended;
    final color = isLended ? AppColors.neon : Colors.orangeAccent;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isLended
                      ? Icons.arrow_upward_rounded
                      : Icons.arrow_downward_rounded,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.personName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark ? Colors.white : Colors.black87,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      LocalDates.format(debt.dateTime, 'MMM dd, yyyy'),
                      style: TextStyle(
                        color: (isDark ? Colors.white : Colors.black)
                            .withValues(alpha: 0.38),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Flexible rather than a bare Text: at a large system font the
              // amount is wide enough to push the row off the screen, and it
              // is the one part that must stay readable, so it wraps instead
              // of being clipped (audit M12).
              Flexible(
                child: Text(
                  Money.format(debt.amountMinor),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (isLended && debt.phoneNumber != null)
                Expanded(
                  child: _actionButton(
                    "REMIND",
                    Icons.message_rounded,
                    AppColors.neon,
                    isDark,
                    () => CommunicationHelper.sendReminder(
                      phoneNumber: debt.phoneNumber!,
                      personName: debt.personName,
                      amountMinor: debt.amountMinor,
                      isLended: true,
                    ),
                  ),
                ),
              if (isLended && debt.phoneNumber != null)
                const SizedBox(width: 12),
              Expanded(
                child: _actionButton(
                  "SETTLE",
                  Icons.check_circle_outline_rounded,
                  isDark ? Colors.white70 : Colors.black54,
                  isDark,
                  () => context.read<DebtBloc>().add(
                    UpdateDebtRequested(debt.copyWith(isSettled: true)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
    String label,
    IconData icon,
    Color color,
    bool isDark,
    VoidCallback onTap,
  ) {
    return PennyOutlineButton(
      text: label,
      onPressed: onTap,
      fullWidth: false,
      leading: Icon(icon, color: color, size: AppIconSize.dense),
    );
  }

  Widget _buildEmptyState() {
    // hasScrollBody: true — AppEmptyView scrolls itself when a large system
    // font makes it taller than the space.
    return const SliverFillRemaining(
      hasScrollBody: true,
      child: AppEmptyView(
        icon: Icons.receipt_long_rounded,
        title: 'NO ACTIVE DEBTS',
        message: 'Money you lent or borrowed will show up here.',
      ),
    );
  }
}
