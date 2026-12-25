// lib/app_shell.dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'app/routes.dart';
import 'core/utils/receipt_process_helper.dart';
import 'core/widgets/bottom_navigation/app_bottom_nav.dart';
import 'core/widgets/buttons/expandable_fab.dart';
import 'core/widgets/feedback/app_toast.dart';
import 'domain/entities/scanned_receipt.dart';
import 'presentation/bloc/transaction_bloc.dart';
import 'presentation/bloc/transaction_state.dart';

/// The frame around the five bottom-nav tabs.
///
/// The tabs themselves come from the router's shell route, which keeps one
/// navigator per branch — so each tab holds its own back stack and its own
/// state — and builds a branch only once it has been visited, so an unopened
/// tab costs nothing (audit M3, M15).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: BlocListener<TransactionBloc, TransactionState>(
        listener: (context, state) {
          if (state.addSuccess) {
            AppToast.success(context, 'Transaction Logged!');
          }
          final error = state.errorMessage;
          if (error != null) {
            AppToast.error(context, error);
          }
        },
        child: SafeArea(child: shell),
      ),
      floatingActionButton: shell.currentIndex == 0
          ? const _AddTransactionFab(key: ValueKey('dashboard-fab'))
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: AppBottomNav(
        currentIndex: shell.currentIndex,
        // `initialLocation: true` on a re-tap pops that tab back to its root,
        // which is what a user expects from a bottom bar.
        onTap: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}

/// The dashboard's three ways to add a transaction.
class _AddTransactionFab extends StatelessWidget {
  const _AddTransactionFab({super.key});

  @override
  Widget build(BuildContext context) {
    return AddTransactionFab(
      onManualEntry: () => context.push(Routes.addExpense),
      onScanReceipt: () async {
        final result = await context.push<ScannedReceipt>(
          Routes.scanReceipt,
        );
        if (result != null && context.mounted) {
          ReceiptProcessHelper.processScanResult(context, result);
        }
      },
      onVoiceEntry: () => context.push(Routes.voiceEntry),
    );
  }
}
