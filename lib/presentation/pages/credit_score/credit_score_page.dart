import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../core/widgets/penny_icon_button.dart';
import '../../../app/di.dart';
import '../../bloc/budget/budget_bloc.dart';
import '../../bloc/credit_score/credit_score_bloc.dart';
import '../../bloc/credit_score/credit_score_event.dart';
import '../../bloc/debt/debt_bloc.dart';
import '../../bloc/transaction_bloc.dart';
import '../../bloc/vault/vault_bloc.dart';
import '../../bloc/credit_score/credit_score_state.dart';
import '../copilot/widgets/health_score_ring.dart';
import 'widgets/credit_factor_tile.dart';
import 'widgets/credit_score_info_sheet.dart';
import 'widgets/lender_referral_sheet.dart';
import '../../../core/utils/local_dates.dart';

/// The credit-score screen, which owns its own bloc.
///
/// [CreditScoreBloc] used to be global, recomputing the score for every user
/// on every transaction change whether or not this screen was ever opened
/// (audit M15). It is created here and closed with the screen.
class CreditScorePage extends StatelessWidget {
  const CreditScorePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<CreditScoreBloc>(
      create: (context) => CreditScoreBloc(
        transactionBloc: context.read<TransactionBloc>(),
        vaultBloc: context.read<VaultBloc>(),
        debtBloc: context.read<DebtBloc>(),
        budgetBloc: context.read<BudgetBloc>(),
        repository: di(),
      ),
      child: const CreditScoreView(),
    );
  }
}

/// The screen itself, separated from the bloc that feeds it.
///
/// Public so a widget test can pump it over a mock [CreditScoreBloc]. Driving
/// [CreditScorePage] instead would build the real bloc, which needs four
/// other blocs and the repository from the service locator, and the test
/// would then be about the bloc rather than about what the screen shows.
class CreditScoreView extends StatelessWidget {
  const CreditScoreView({super.key});

  /// 0-100 scale, matching the existing Financial Health Score bands.
  /// "Good" territory and above is where a referral becomes plausible.
  static const int _referralThreshold = 70;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Credit Score',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const PennyBackButton(),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            tooltip: 'How this is calculated',
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => const CreditScoreInfoSheet(),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: BlocBuilder<CreditScoreBloc, CreditScoreState>(
          builder: (context, state) {
            if (state is CreditScoreError) {
              // Retry used to be missing: the score could fail and the only
              // way back was to leave the screen (audit H8).
              return AppErrorView(
                message: state.message,
                onRetry: () => context.read<CreditScoreBloc>().add(
                  const LoadCreditScoreRequested(),
                ),
              );
            }
            if (state is! CreditScoreLoaded) {
              return const AppLoadingView(label: 'Working out your score');
            }

            final score = state.score;
            if (!score.hasEnoughData) {
              // Not an error and not a blank screen: the score genuinely does
              // not exist yet, and the user is told what would create it
              // (audit H8). AppEmptyView rather than a hand-rolled Column so
              // the colours come from the theme (audit L4) and the text can
              // scroll at a 2x system font instead of overflowing (audit M13).
              return const AppEmptyView(
                icon: Icons.badge_rounded,
                title: 'Your Credit Score is still learning',
                message:
                    'Keep logging income, expenses, and savings for a few '
                    "weeks — your score appears automatically once "
                    "there's enough history to trust it.",
              );
            }

            return ListView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              children: [
                HealthScoreRing(
                  score: score.overallScore,
                  title: 'CREDIT SCORE',
                  icon: Icons.badge_rounded,
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'Updated ${LocalDates.format(score.calculatedAt, 'MMM d')}'
                    '${score.scoreDelta != null ? '  ·  ${_trendLabel(score.scoreDelta!)}' : ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                _sectionHeader(
                  'WHAT MAKES UP YOUR SCORE',
                  Icons.donut_large_rounded,
                ),
                const SizedBox(height: 12),
                for (final factor in score.factors)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: CreditFactorTile(factor: factor),
                  ),
                if (score.overallScore >= _referralThreshold) ...[
                  const SizedBox(height: 16),
                  _buildLenderBanner(
                    context,
                    isDark,
                    score.overallScore,
                    score.band,
                    state.referralSubmitted,
                  ),
                ],
                const SizedBox(height: 32),
              ],
            );
          },
        ),
      ),
    );
  }

  String _trendLabel(int delta) {
    if (delta > 0) return '▲ +$delta vs last month';
    if (delta < 0) return '▼ $delta vs last month';
    return 'No change vs last month';
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.grey, size: 16),
        const SizedBox(width: 8),
        // A bare Text in a Row takes its full single-line width and runs off
        // the right at a large system font (audit M12).
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              color: Colors.grey,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLenderBanner(
    BuildContext context,
    bool isDark,
    int overallScore,
    String band,
    bool referralSubmitted,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.neon.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.neon.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_offer_rounded,
                color: AppColors.neon,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'You may qualify for a personal loan',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: isDark ? Colors.white : AppColors.textOnLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Based on your $band Credit Score, we can connect you with a Penny lending partner. '
            'Nothing is shared until you confirm.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: isDark
                  ? AppColors.textOnDarkMuted
                  : AppColors.textOnLightMuted,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: referralSubmitted
                  ? null
                  : () => showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      // The sheet is a route, so it is built under the
                      // Navigator and not under this screen's BlocProvider.
                      // Without handing the bloc across, the sheet's
                      // BlocConsumer threw ProviderNotFoundException the
                      // moment it opened and the consent step could not be
                      // reached at all (audit H8).
                      builder: (_) => BlocProvider<CreditScoreBloc>.value(
                        value: context.read<CreditScoreBloc>(),
                        child: LenderReferralSheet(
                          score: overallScore,
                          band: band,
                        ),
                      ),
                    ),
              child: Text(
                referralSubmitted ? 'Request Sent' : 'Connect Me With a Lender',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
