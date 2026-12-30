import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/di.dart';
import '../../../app/routes.dart';
import '../../bloc/copilot/copilot_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import 'widgets/challenge_analytics_view.dart';

/// Builds a [CopilotBloc] for one screen.
///
/// The bloc is no longer global (audit M15), and these screens are reachable
/// from more than one place, so each one owns its own and closes it on the
/// way out. A load is two reads plus local maths — no AI call — which is why
/// a per-screen instance is cheaper than keeping one alive for every user.
class ChallengeAnalyticsPage extends StatelessWidget {
  const ChallengeAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CopilotBloc>(
      create: (context) => CopilotBloc(
        transactionBloc: context.read<TransactionBloc>(),
        chatRepository: di(),
        copilotRepository: di(),
        authRepository: di(),
      ),
      child: Builder(
        builder: (context) => ChallengeAnalyticsView(
          onOpenVault: () => context.push(Routes.onyx),
        ),
      ),
    );
  }
}
