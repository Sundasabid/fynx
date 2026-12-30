import 'package:flutter/material.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/theme_surfaces.dart';
import '../../../../core/widgets/penny_icon_button.dart';
import '../../../../domain/entities/planned_purchase.dart';
import '../../../../domain/entities/savings_plan.dart';
import 'purchase_plan_parts.dart';
import '../../../widgets/account_currency.dart';

/// The savings plan for one purchase.
///
/// What this screen showed before was largely invented. It looked for
/// `DAILY_TARGET:`, `WEEKLY_TARGET:`, `CATEGORICAL_CUTS:` and
/// `STRATEGY_POINTS:` lines in the model's reply, and the server's prompt
/// asks for none of them — it asks for brief prose. So every plan ever
/// opened showed "DAILY TARGET 0 PKR" and "WEEKLY GOAL 0 PKR", an empty
/// "CATEGORY TRIMMING PLAN" reading "AI analyzing details..." for ever, an
/// empty "ACTION STEPS" card, and a "TIMELINE PROGRESS" bar hardcoded to a
/// quarter full.
///
/// The two targets and the bar are arithmetic on the amount and the dates
/// ([SavingsPlan]), so they are worked out rather than hoped for. The two
/// sections that could never fill are gone, and the advice is shown as what
/// it is: a paragraph.
class PurchasePlanView extends StatelessWidget {
  const PurchasePlanView({super.key, required this.purchase, this.now});

  final PlannedPurchase purchase;

  /// Fixed by a test; the screen itself reads the clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final plan = SavingsPlan.of(purchase, now: now);

    return Scaffold(
      backgroundColor: Theme.of(context).cardSurface,
      appBar: AppBar(
        title: const Text(
          'PURCHASE PLAN',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: const PennyBackButton(),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        children: [
          _Hero(name: purchase.name, amountMinor: purchase.amountMinor),
          const SizedBox(height: 32),
          const _SectionHeader('TIMELINE PROGRESS'),
          const SizedBox(height: 16),
          PlanTimeline(plan: plan),
          const SizedBox(height: 32),
          const _SectionHeader('WHAT TO SET ASIDE'),
          const SizedBox(height: 16),
          PlanTargets(plan: plan),
          const SizedBox(height: 32),
          if (purchase.isAiLoading)
            const PlanAdviceLoading()
          else if ((purchase.aiAdvice ?? '').trim().isNotEmpty)
            PlanAdvice(text: purchase.aiAdvice!.trim()),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.name, required this.amountMinor});

  final String name;
  final int amountMinor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.neon.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.neon.withValues(alpha: 0.2),
                blurRadius: 40,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(
            Icons.shopping_bag_rounded,
            color: AppColors.neon,
            size: 48,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          name.toUpperCase(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${context.money(amountMinor)} Target',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            color: AppColors.neon,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.5,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
      ),
    );
  }
}
