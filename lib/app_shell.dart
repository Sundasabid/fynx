// lib/app_shell.dart
import 'package:penny/presentation/pages/Dashboard/dashboard.dart';
import 'package:penny/presentation/pages/add_expense.dart';
import 'package:penny/presentation/pages/profile/profile_page.dart';
import 'package:penny/presentation/pages/sms/sms_history_page.dart';
import 'package:penny/presentation/pages/copilot/copilot_page.dart';
import 'package:flutter/material.dart';

import 'core/widgets/bottom_navigation/app_bottom_nav.dart';
import 'core/widgets/buttons/expandable_fab.dart';
import 'core/widgets/feedback/app_toast.dart';
import 'core/widgets/paywall/premium_gate.dart';
import 'data/services/supabase_functions_client.dart';
import 'presentation/pages/receipts/scan_receipt_page.dart';
import 'presentation/pages/receipts/receipts_gallery_page.dart';
import 'presentation/pages/subscription_upgrade/upgrade_to_pro_page.dart';
import 'presentation/pages/voice/voice_transaction_screen.dart';
import 'core/utils/receipt_process_helper.dart';
import 'presentation/bloc/transaction_bloc.dart';
import 'presentation/bloc/transaction_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  bool _checkingLimit = false;

  /// Server-enforced free-tier daily cap (5/day each) on Voice entry and
  /// OCR scanning — see supabase/functions/check-usage-limit. Returns
  /// whether the caller may proceed; shows the upgrade prompt and returns
  /// false otherwise. Premium users always get `true` without consuming
  /// their "unlimited" allowance against any counter.
  Future<bool> _checkUsageLimit(String feature) async {
    if (_checkingLimit) return false;
    setState(() => _checkingLimit = true);
    try {
      final result = await SupabaseFunctionsClient.invoke(
        'check-usage-limit',
        body: {'feature': feature},
      );
      final allowed = result['allowed'] == true;
      if (!allowed && mounted) {
        AppToast.error(context, "You've used today's free limit. Upgrade for unlimited access.");
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const UpgradeToProPage()),
        );
      }
      return allowed;
    } catch (e) {
      // Fail closed is the wrong call for a network hiccup on a feature
      // that isn't security/revenue-critical the way payment is — let the
      // user through rather than block a legitimate action on our outage.
      return true;
    } finally {
      if (mounted) setState(() => _checkingLimit = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: BlocListener<TransactionBloc, TransactionState>(
        listener: (context, state) {
          if (state.addSuccess) {
            AppToast.success(context, 'Transaction Logged!');
          }
          if (state.errorMessage != null) {
            AppToast.error(context, 'Error: ${state.errorMessage}');
          }
        },
        child: SafeArea(
          child: IndexedStack(
            index: _index,
            children: const [
              DashboardPage(), // 0 → Home
              ReceiptsGalleryPage(), // 1 → Receipts
              PremiumGate(featureName: 'Co-Pilot', child: CopilotPage()), // 2 → Co-Pilot
              SmsHistoryPage(), // 3 → Messages (forwarded SMS transactions)
              ProfilePage(), // 4 → Profile
            ],
          ),
        ),
      ),
      floatingActionButton: (_index == 0)
          ? AddTransactionFab(
              onManualEntry: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AddExpensePage()),
                );
              },
              onScanReceipt: () async {
                if (!await _checkUsageLimit('ocr')) return;
                if (!context.mounted) return;
                final result = await Navigator.of(context).push<Map<String, dynamic>>(
                  MaterialPageRoute(builder: (_) => const ScanReceiptPage()),
                );
                if (result != null && context.mounted) {
                  ReceiptProcessHelper.processScanResult(context, result);
                }
              },
              onVoiceEntry: () async {
                if (!await _checkUsageLimit('voice')) return;
                if (!context.mounted) return;
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const VoiceTransactionScreen()),
                );
              },
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: AppBottomNav(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
      ),
    );
  }
}
