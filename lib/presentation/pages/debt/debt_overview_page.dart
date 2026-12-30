// Audit reference: AUDIT_REPORT.md — H25 (settling every debt left a blank
// screen rather than the empty state, SETTLE could not be undone and said
// nothing when it failed, and no amount here carried a currency), M9
// (368-line screen) and H8.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/utils/communication_helper.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../domain/entities/debt.dart';
import '../../bloc/debt/debt_bloc.dart';
import '../../bloc/debt/debt_event.dart';
import '../../bloc/debt/debt_state.dart';
import 'widgets/debt_row.dart';
import 'widgets/debt_summary_cards.dart';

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

  Future<void> _settle(DebtEntity debt) async {
    // Nothing in the app can un-settle a debt, so this is the last the
    // person will see of the record. One tap, with no way back and no
    // question asked, was too little for that (CLAUDE.md §9).
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Settle this debt?'),
        content: Text(
          debt.type == DebtType.lended
              ? '${debt.personName} has paid you back in full. '
                    'This removes it from your active debts.'
              : 'You have paid ${debt.personName} back in full. '
                    'This removes it from your active debts.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('SETTLE'),
          ),
        ],
      ),
    );

    if (!(confirmed ?? false) || !mounted) return;
    context.read<DebtBloc>().add(
      UpdateDebtRequested(debt.copyWith(isSettled: true)),
    );
  }

  void _remind(DebtEntity debt) => CommunicationHelper.sendReminder(
    phoneNumber: debt.phoneNumber!,
    personName: debt.personName,
    amountMinor: debt.amountMinor,
    isLended: true,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return BlocListener<DebtBloc, DebtState>(
      listenWhen: (previous, current) => previous.failure != current.failure,
      listener: (context, state) {
        final message = state.errorMessage;
        // Only when there are rows: with none, the error view below says it
        // in place of the list, and saying it twice helps nobody. A settle
        // that failed used to say nothing at all (audit H25).
        if (message != null && state.debts.isNotEmpty) {
          AppToast.error(context, message);
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          title: Text(
            'DEBTS & LENDING',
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
        body: _DebtBody(onRetry: _load, onSettle: _settle, onRemind: _remind),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push(Routes.addDebt),
          backgroundColor: AppColors.neon,
          foregroundColor: Colors.black,
          icon: const Icon(Icons.add, fontWeight: FontWeight.w900),
          label: const Text(
            'ADD ENTRY',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }
}

/// The four states of the debts list.
///
/// Its own widget so the page's `build` stays inside the §10 budget and so
/// only the list rebuilds when the bloc emits.
class _DebtBody extends StatelessWidget {
  const _DebtBody({
    required this.onRetry,
    required this.onSettle,
    required this.onRemind,
  });

  final VoidCallback onRetry;
  final void Function(DebtEntity debt) onSettle;
  final void Function(DebtEntity debt) onRemind;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DebtBloc, DebtState>(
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
          return AppErrorView(message: error, onRetry: onRetry);
        }

        // Worked out once and used for the count, the rows and the empty
        // state alike. The list used to walk every debt including the
        // settled ones, rendering each as a zero-height box, while the
        // empty check asked whether there were any debts at all — so
        // settling the last one left a header reading "0 Items" over
        // nothing, and never the empty state (audit H25).
        final active = <DebtEntity>[
          for (final debt in state.debts)
            if (!debt.isSettled) debt,
        ];
        var lendedMinor = 0;
        var borrowedMinor = 0;
        for (final debt in active) {
          if (debt.type == DebtType.lended) {
            lendedMinor += debt.amountMinor;
          } else {
            borrowedMinor += debt.amountMinor;
          }
        }

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: DebtSummaryCards(
                lendedMinor: lendedMinor,
                borrowedMinor: borrowedMinor,
              ),
            ),
            SliverToBoxAdapter(child: DebtSectionHeader(count: active.length)),
            if (active.isEmpty)
              // hasScrollBody: true — AppEmptyView scrolls itself when a
              // large system font makes it taller than the space.
              const SliverFillRemaining(
                hasScrollBody: true,
                child: AppEmptyView(
                  icon: Icons.receipt_long_rounded,
                  title: 'NO ACTIVE DEBTS',
                  message: 'Money you lent or borrowed will show up here.',
                ),
              )
            else
              SliverList.builder(
                itemCount: active.length,
                itemBuilder: (context, index) {
                  final debt = active[index];
                  return DebtRow(
                    key: ValueKey(debt.id),
                    debt: debt,
                    onRemind:
                        debt.type == DebtType.lended && debt.phoneNumber != null
                        ? () => onRemind(debt)
                        : null,
                    onSettle: () => onSettle(debt),
                  );
                },
              ),
            const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
          ],
        );
      },
    );
  }
}
