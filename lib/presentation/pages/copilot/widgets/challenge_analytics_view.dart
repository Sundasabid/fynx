import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/widgets/penny_icon_button.dart';
import '../../../../domain/entities/challenge_month.dart';
import '../../../../domain/entities/penny_challenge.dart';
import '../../../bloc/auth/auth_bloc.dart';
import '../../../bloc/copilot/copilot_bloc.dart';
import '../../../bloc/copilot/copilot_state.dart';
import 'challenge_history_tile.dart';
import 'challenge_stats_row.dart';
import 'challenge_trend_chart.dart';
import 'onyx_vault_card.dart';

/// The Challenge Hub: the Onyx vault, totals, the completion trend and the
/// history list.
///
/// Public so a test can mount it without the page's own [BlocProvider].
class ChallengeAnalyticsView extends StatelessWidget {
  const ChallengeAnalyticsView({required this.onOpenVault, super.key});

  /// Where the vault card leads. Passed in, so the view holds no router.
  final VoidCallback onOpenVault;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Challenge Hub',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const PennyBackButton(),
      ),
      body: SafeArea(
        child: BlocBuilder<CopilotBloc, CopilotState>(
          builder: (context, state) {
            if (state is! CopilotLoaded) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.neon),
              );
            }
            return _Loaded(
              challenges: state.challenges,
              onOpenVault: onOpenVault,
            );
          },
        ),
      ),
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({required this.challenges, required this.onOpenVault});

  final List<PennyChallenge> challenges;
  final VoidCallback onOpenVault;

  @override
  Widget build(BuildContext context) {
    final completed = challenges.where((c) => c.isCompleted).length;
    // Only the point total is read, so the header does not rebuild when any
    // other part of the signed-in user changes.
    final points = context.select<AuthBloc, int>(
      (bloc) => bloc.state.user.onyxPoints,
    );

    // A header block plus a built list, so the challenge rows are only
    // created as they scroll into view (audit H6).
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              // ListView stretched its children; a Column must be told to.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OnyxVaultCard(points: points, onTap: onOpenVault),
                const SizedBox(height: 32),
                const _SectionHeader('PERFORMANCE'),
                const SizedBox(height: 16),
                ChallengeStatsRow(
                  total: challenges.length,
                  completed: completed,
                ),
                const SizedBox(height: 32),
                const _SectionHeader('COMPLETION TREND'),
                const SizedBox(height: 16),
                ChallengeTrendChart(
                  months: ChallengeMonth.lastMonths(challenges),
                ),
                const SizedBox(height: 40),
                _SectionHeader(
                  'HISTORY',
                  trailing: challenges.length == 1
                      ? '1 item'
                      : '${challenges.length} items',
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          sliver: challenges.isEmpty
              ? const SliverToBoxAdapter(child: ChallengeHistoryEmpty())
              : SliverList.builder(
                  itemCount: challenges.length,
                  itemBuilder: (context, index) {
                    final challenge = challenges[index];
                    return ChallengeHistoryTile(
                      key: ValueKey<String>(challenge.id),
                      challenge: challenge,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.label, {this.trailing});

  final String label;
  final String? trailing;

  static const _labelStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w900,
    color: Colors.grey,
    letterSpacing: 1.2,
  );

  @override
  Widget build(BuildContext context) {
    final trailing = this.trailing;
    if (trailing == null) {
      return Text(label, style: _labelStyle);
    }
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 12,
      runSpacing: 4,
      children: [
        Text(label, style: _labelStyle),
        Text(
          trailing,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.grey,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
