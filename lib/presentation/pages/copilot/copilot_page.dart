import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../app/di.dart';
import '../../../config/themes/app_colors.dart';
import '../../../config/themes/app_dimens.dart';
import '../../../config/themes/theme_surfaces.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../bloc/copilot/copilot_bloc.dart';
import '../../bloc/copilot/copilot_event.dart';
import '../../bloc/copilot/copilot_state.dart';
import '../../bloc/transaction_bloc.dart';
import '../credit_score/widgets/credit_score_preview_card.dart';
import 'widgets/health_score_ring.dart';
import 'widgets/challenge_card.dart';
import 'widgets/purchase_planner_card.dart';
import 'widgets/add_purchase_sheet.dart';
import 'widgets/subscription_card.dart';
import 'widgets/forecast_chart.dart';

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
      child: const _CopilotView(),
    );
  }
}

class _CopilotView extends StatefulWidget {
  const _CopilotView();

  @override
  State<_CopilotView> createState() => _CopilotViewState();
}

class _CopilotViewState extends State<_CopilotView> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        // BlocConsumer, not BlocBuilder: accepting or completing a challenge
        // is applied by the server now, not written locally (audit H9), so a
        // refused call has to be reported rather than silently shown as
        // done. The bloc clears the message on the emit that follows, so
        // this fires once per failure.
        child: BlocConsumer<CopilotBloc, CopilotState>(
          listenWhen: (p, c) =>
              c is CopilotLoaded &&
              c.challengeActionError != null &&
              (p is! CopilotLoaded ||
                  p.challengeActionError != c.challengeActionError),
          listener: (context, state) => AppToast.error(
            context,
            (state as CopilotLoaded).challengeActionError!,
          ),
          builder: (context, state) {
            if (state is CopilotInitial || state is CopilotLoading) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.neon),
              );
            }

            if (state is CopilotLoaded) {
              // Three slivers — header, the planned-purchase list, then the
              // rest — so the cards are built as they scroll in (audit H6).
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      20,
                      AppSpacing.lg,
                      0,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        // ListView stretched its children; a Column must be
                        // told to.
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // HEADER
                          Row(
                            children: [
                              const Icon(
                                Icons.rocket_launch_rounded,
                                color: AppColors.neon,
                                size: AppIconSize.lg,
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Co-Pilot',
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    'Your AI financial advisor',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 28),

                          // 1. HEALTH SCORE
                          HealthScoreRing(score: state.healthScore),
                          const SizedBox(height: 16),
                          const CreditScorePreviewCard(),
                          const SizedBox(height: 28),

                          // 2. WEEKLY CHALLENGE
                          _sectionHeader(
                            'WEEKLY CHALLENGE',
                            Icons.emoji_events_rounded,
                          ),
                          const SizedBox(height: 12),
                          ChallengeCard(
                            challenge: state.activeChallenge,
                            isLoading: state.isChallengeLoading,
                            onAccept: () => context.read<CopilotBloc>().add(
                              const AcceptChallenge(),
                            ),
                            onComplete: () => context.read<CopilotBloc>().add(
                              const CompleteChallenge(),
                            ),
                            onGenerate: () => context.read<CopilotBloc>().add(
                              const GenerateNewChallenge(),
                            ),
                          ),
                          const SizedBox(height: 28),

                          // 3. PURCHASE PLANNER
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _sectionHeader(
                                'PURCHASE PLANNER',
                                Icons.shopping_bag_rounded,
                              ),
                              GestureDetector(
                                onTap: () => _showAddPurchaseSheet(context),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.neon,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.add,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Plan',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                  if (state.purchases.isEmpty)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: theme.cardSurface,
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.lightbulb_outline_rounded,
                                color: AppColors.neon.withValues(alpha: 0.4),
                                size: AppIconSize.lg,
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Planning a big purchase?',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Tap "+ Plan" and Fynx will tell you\nexactly how to afford it.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      sliver: SliverList.builder(
                        itemCount: state.purchases.length,
                        itemBuilder: (context, index) {
                          final purchase = state.purchases[index];
                          return PurchasePlannerCard(
                            key: ValueKey<String>(purchase.id),
                            purchase: purchase,
                            onRemove: () => context.read<CopilotBloc>().add(
                              RemovePlannedPurchase(purchaseId: purchase.id),
                            ),
                          );
                        },
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 28),

                          // 4. SPENDING FORECAST
                          _sectionHeader(
                            'SPENDING FORECAST',
                            Icons.show_chart_rounded,
                          ),
                          const SizedBox(height: 12),
                          ForecastChart(
                            actualDailySpendMinor: state.actualDailySpendMinor,
                            projectedMonthEndMinor:
                                state.projectedMonthEndMinor,
                          ),
                          const SizedBox(height: 28),

                          // 5. SUBSCRIPTIONS
                          _sectionHeader(
                            'DETECTED SUBSCRIPTIONS',
                            Icons.autorenew_rounded,
                          ),
                          const SizedBox(height: 12),
                          SubscriptionCard(
                            subscriptions: state.subscriptions,
                            totalFixedCostsMinor: state.totalFixedCostsMinor,
                          ),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }

            if (state is CopilotError) {
              return Center(child: Text(state.message));
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.grey, size: 16),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  void _showAddPurchaseSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddPurchaseSheet(
        onAdd: (name, amountMinor, date) {
          context.read<CopilotBloc>().add(
            AddPlannedPurchase(
              name: name,
              amountMinor: amountMinor,
              targetDate: date,
            ),
          );
        },
      ),
    );
  }
}
