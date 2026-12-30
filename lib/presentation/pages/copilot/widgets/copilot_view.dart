import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../config/themes/app_dimens.dart';
import '../../../../core/widgets/feedback/app_toast.dart';
import '../../../../core/widgets/feedback/screen_state_views.dart';
import '../../../bloc/copilot/copilot_bloc.dart';
import '../../../bloc/copilot/copilot_event.dart';
import '../../../bloc/copilot/copilot_state.dart';
import '../../credit_score/widgets/credit_score_preview_card.dart';
import 'add_purchase_sheet.dart';
import 'challenge_card.dart';
import 'copilot_header.dart';
import 'copilot_section_header.dart';
import 'forecast_chart.dart';
import 'health_score_ring.dart';
import 'plan_purchase_button.dart';
import 'purchase_planner_card.dart';
import 'purchase_planner_empty.dart';
import 'subscription_card.dart';

/// The Co-Pilot tab's contents, under a [CopilotBloc].
///
/// Public and separate from the page so a widget test can put it under a
/// bloc of its own: the page creates the real one, which would need the
/// whole repository stack behind it.
class CopilotView extends StatelessWidget {
  const CopilotView({super.key});

  static const EdgeInsets _gutter = EdgeInsets.symmetric(
    horizontal: AppSpacing.lg,
  );

  void _openAddPurchase(BuildContext context) {
    final bloc = context.read<CopilotBloc>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddPurchaseSheet(
        onAdd: (name, amountMinor, date) => bloc.add(
          AddPlannedPurchase(
            name: name,
            amountMinor: amountMinor,
            targetDate: date,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        // BlocConsumer, not BlocBuilder: accepting or completing a challenge
        // is applied by the server now, not written locally (audit H9), so a
        // refused call has to be reported rather than silently shown as
        // done. The bloc clears the message on the emit that follows, so
        // this fires once per failure.
        child: BlocConsumer<CopilotBloc, CopilotState>(
          listenWhen: (previous, current) =>
              current is CopilotLoaded &&
              current.challengeActionError != null &&
              (previous is! CopilotLoaded ||
                  previous.challengeActionError !=
                      current.challengeActionError),
          listener: (context, state) => AppToast.error(
            context,
            (state as CopilotLoaded).challengeActionError!,
          ),
          builder: (context, state) => switch (state) {
            CopilotLoaded() => _Loaded(
              state: state,
              onPlanPurchase: () => _openAddPurchase(context),
            ),
            // A dead end before: the message with nothing to do about it,
            // and a blank screen for anything else (CLAUDE.md §3).
            CopilotError(:final message) => AppErrorView(
              message: message,
              onRetry: () =>
                  context.read<CopilotBloc>().add(LoadCopilotRequested()),
            ),
            _ => const AppLoadingView(label: 'Reading your month'),
          },
        ),
      ),
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({required this.state, required this.onPlanPurchase});

  final CopilotLoaded state;
  final VoidCallback onPlanPurchase;

  @override
  Widget build(BuildContext context) {
    // Three slivers — header, the planned-purchase list, then the rest — so
    // the cards are built as they scroll in (audit H6).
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
            child: _Top(state: state, onPlanPurchase: onPlanPurchase),
          ),
        ),
        SliverPadding(
          padding: CopilotView._gutter,
          sliver: state.purchases.isEmpty
              ? const SliverToBoxAdapter(child: PurchasePlannerEmpty())
              : SliverList.builder(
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
          padding: CopilotView._gutter,
          sliver: SliverToBoxAdapter(child: _Bottom(state: state)),
        ),
      ],
    );
  }
}

/// Header, health, challenge and the planner's own heading.
class _Top extends StatelessWidget {
  const _Top({required this.state, required this.onPlanPurchase});

  final CopilotLoaded state;
  final VoidCallback onPlanPurchase;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<CopilotBloc>();

    return Column(
      // ListView stretched its children; a Column must be told to.
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CopilotHeader(),
        const SizedBox(height: 28),
        HealthScoreRing(score: state.healthScore),
        const SizedBox(height: 16),
        const CreditScorePreviewCard(),
        const SizedBox(height: 28),
        const CopilotSectionHeader(
          title: 'WEEKLY CHALLENGE',
          icon: Icons.emoji_events_rounded,
        ),
        const SizedBox(height: 12),
        ChallengeCard(
          challenge: state.activeChallenge,
          isLoading: state.isChallengeLoading,
          onAccept: () => bloc.add(const AcceptChallenge()),
          onComplete: () => bloc.add(const CompleteChallenge()),
          onGenerate: () => bloc.add(const GenerateNewChallenge()),
        ),
        const SizedBox(height: 28),
        // A Wrap, because the heading and the button together are wider than
        // a small phone at a large system font.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            const CopilotSectionHeader(
              title: 'PURCHASE PLANNER',
              icon: Icons.shopping_bag_rounded,
            ),
            PlanPurchaseButton(onPressed: onPlanPurchase),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// The forecast and the subscriptions it found.
class _Bottom extends StatelessWidget {
  const _Bottom({required this.state});

  final CopilotLoaded state;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 28),
        const CopilotSectionHeader(
          title: 'SPENDING FORECAST',
          icon: Icons.show_chart_rounded,
        ),
        const SizedBox(height: 12),
        ForecastChart(
          actualDailySpendMinor: state.actualDailySpendMinor,
          projectedMonthEndMinor: state.projectedMonthEndMinor,
        ),
        const SizedBox(height: 28),
        const CopilotSectionHeader(
          title: 'DETECTED SUBSCRIPTIONS',
          icon: Icons.autorenew_rounded,
        ),
        const SizedBox(height: 12),
        SubscriptionCard(
          subscriptions: state.subscriptions,
          totalFixedCostsMinor: state.totalFixedCostsMinor,
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}
