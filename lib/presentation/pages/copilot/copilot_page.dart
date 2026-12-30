// Audit reference: AUDIT_REPORT.md — H26 (an error state with nothing to do
// about it and a blank screen for anything unmatched), M9 (362-line screen)
// and H8 (no widget test).
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../bloc/copilot/copilot_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import 'widgets/copilot_view.dart';

/// The Co-Pilot tab.
///
/// Owns the co-pilot bloc, which used to be created globally in `main.dart`
/// so that every user paid for its reads and maths whether or not they ever
/// opened this tab. It is created with this screen and closed with it; the
/// credit-score bloc went the same way, to the card and screen that use it
/// (audit M15).
class CopilotPage extends StatelessWidget {
  const CopilotPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CopilotBloc>(
      create: (context) => CopilotBloc(
        transactionBloc: context.read<TransactionBloc>(),
        chatRepository: di(),
        copilotRepository: di(),
        authRepository: di(),
      ),
      child: const CopilotView(),
    );
  }
}
