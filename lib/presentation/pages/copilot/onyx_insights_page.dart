// Audit reference: AUDIT_REPORT.md — H27 (three nested BlocBuilders that
// rebuilt the whole screen on any emit of any of three blocs, a streak
// recomputed inside `build`, and a neon "VIEW ALL" that did nothing), M9
// (414-line screen) and H8. The rewards catalogue this screen offers is
// H21, and is waiting on a product decision.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../app/di.dart';
import '../../../domain/entities/logging_streak.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/copilot/copilot_bloc.dart';
import '../../bloc/copilot/copilot_state.dart';
import '../../bloc/transaction_bloc.dart';
import 'widgets/onyx_balance_card.dart';
import 'widgets/onyx_rewards_list.dart';

/// Builds a [CopilotBloc] for one screen.
///
/// The bloc is no longer global (audit M15), and these screens are reachable
/// from more than one place, so each one owns its own and closes it on the
/// way out. A load is two reads plus local maths — no AI call — which is why
/// a per-screen instance is cheaper than keeping one alive for every user.
class OnyxInsightsPage extends StatelessWidget {
  const OnyxInsightsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CopilotBloc>(
      create: (context) => CopilotBloc(
        transactionBloc: context.read<TransactionBloc>(),
        chatRepository: di(),
        copilotRepository: di(),
        authRepository: di(),
      ),
      child: const OnyxInsightsView(),
    );
  }
}

/// What the Onyx screen shows, under the blocs it reads.
///
/// Public and separate from the page so a widget test can supply its own
/// blocs rather than the whole repository stack.
class OnyxInsightsView extends StatelessWidget {
  const OnyxInsightsView({super.key});

  @override
  Widget build(BuildContext context) {
    // Three `select`s rather than three nested BlocBuilders. The screen used
    // to rebuild entirely — streak arithmetic and all — whenever any of the
    // three blocs emitted anything at all, for three figures that rarely
    // change (CLAUDE.md §1, "listen to the smallest piece of state").
    final points = context.select<AuthBloc, int>(
      (bloc) => bloc.state.user.onyxPoints,
    );
    final challenges = context.select<CopilotBloc, int>((bloc) {
      final state = bloc.state;
      return state is CopilotLoaded
          ? state.challenges.where((challenge) => challenge.isCompleted).length
          : 0;
    });
    final streak = context.select<TransactionBloc, LoggingStreak>(
      (bloc) => LoggingStreak.from(bloc.state.recentTransactions),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: CustomScrollView(
        slivers: [
          const _OnyxAppBar(),
          SliverToBoxAdapter(child: OnyxBalanceCard(points: points)),
          SliverToBoxAdapter(
            child: OnyxStatBoxes(
              challenges: challenges,
              streakLabel: streak.label,
            ),
          ),
          const SliverToBoxAdapter(
            child: OnyxSectionHeader(title: 'Onyx Rewards'),
          ),
          const SliverToBoxAdapter(child: OnyxRewardsList()),
          const SliverPadding(padding: EdgeInsets.only(bottom: 40)),
        ],
      ),
    );
  }
}

class _OnyxAppBar extends StatelessWidget {
  const _OnyxAppBar();

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 0,
      floating: true,
      backgroundColor: Colors.black,
      elevation: 0,
      leading: IconButton(
        tooltip: 'Go back',
        icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        'ONYX INSIGHTS',
        style: TextStyle(
          letterSpacing: 2,
          fontWeight: FontWeight.w900,
          fontSize: 14,
          color: Colors.white,
        ),
      ),
      centerTitle: true,
    );
  }
}
