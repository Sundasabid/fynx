import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../config/themes/app_dimens.dart';
import '../../../../core/utils/currency_helper.dart';
import '../../../../core/widgets/feedback/app_toast.dart';
import '../../../../core/widgets/feedback/screen_state_views.dart';
import '../../../../domain/entities/subscription.dart';
import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/subscription/subscription_bloc.dart';
import '../../bloc/subscription/subscription_event.dart';
import '../../bloc/subscription/subscription_state.dart';
import 'package:go_router/go_router.dart';
import 'package:penny/app/routes.dart';
import 'package:penny/core/money/money.dart';

class SubscriptionRadarPage extends StatefulWidget {
  const SubscriptionRadarPage({super.key});

  @override
  State<SubscriptionRadarPage> createState() => _SubscriptionRadarPageState();
}

class _SubscriptionRadarPageState extends State<SubscriptionRadarPage> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      context.read<SubscriptionBloc>().add(LoadSubscriptionsRequested());

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthBloc>().state.user;
    final symbol = CurrencyHelper.getSymbol(user.currency);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Subscription Radar',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: BlocBuilder<SubscriptionBloc, SubscriptionState>(
        builder: (context, state) {
          if (state.isLoading && state.subscriptions.isEmpty) {
            return const AppLoadingView(label: 'Loading subscriptions');
          }

          // Retry used to be missing here too (audit H8).
          final error = state.errorMessage;
          if (error != null && state.subscriptions.isEmpty) {
            return AppErrorView(message: error, onRetry: _load);
          }

          final subs = state.subscriptions;

          // What the subscriptions cost in a month, normalised: a yearly
          // bill is divided, a weekly one multiplied. Integer division
          // truncates the odd paisa, which is the right side to err on for
          // a figure the user reads as "about this much a month".
          var totalMonthlyMinor = 0;
          for (final s in subs) {
            switch (s.cycle) {
              case BillingCycle.monthly:
                totalMonthlyMinor += s.amountMinor;
              case BillingCycle.yearly:
                totalMonthlyMinor += s.amountMinor ~/ 12;
              case BillingCycle.weekly:
                totalMonthlyMinor += s.amountMinor * 4;
            }
          }

          // A Column with the header fixed above an Expanded list used to
          // overflow at a large system font: the header grows with the font
          // and the list cannot give it the room (audit M12/M13). The header
          // scrolls with the rows now, so there is nothing left to overflow.
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _buildSummaryHeader(totalMonthlyMinor, symbol),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              if (subs.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: true,
                  child: _buildEmptyState(),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  sliver: SliverList.builder(
                    itemCount: subs.length,
                    itemBuilder: (context, index) {
                      return _buildSubscriptionCard(
                        subs[index],
                        symbol,
                        context,
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.neon,
        onPressed: () {
          context.push(Routes.addSubscription);
        },
        child: const Icon(Icons.add_alert, color: Colors.white),
      ),
    );
  }

  Widget _buildSummaryHeader(int totalMinor, String symbol) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.neon.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.neon.withValues(alpha: 0.15),
            spreadRadius: 4,
            blurRadius: 20,
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'MONTHLY FIXED COSTS',
            style: TextStyle(
              letterSpacing: 1.5,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$symbol${Money.format(totalMinor)}',
            style: const TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.bold,
              color: AppColors.neon,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionCard(
    SubscriptionEntity sub,
    String symbol,
    BuildContext context,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(
      sub.nextDueDate.year,
      sub.nextDueDate.month,
      sub.nextDueDate.day,
    );

    final diff = due.difference(today).inDays;

    Color glowColor = AppColors.neon;
    String status = 'Due in $diff days';

    if (diff <= 0) {
      glowColor = Colors.redAccent;
      status = diff == 0 ? 'DUE TODAY' : 'OVERDUE';
    } else if (diff <= 3) {
      glowColor = Colors.amber;
      status = 'Due in $diff days';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: glowColor.withValues(alpha: 0.5), width: 1),
        boxShadow: [
          BoxShadow(
            color: glowColor.withValues(alpha: 0.1),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              backgroundColor: glowColor.withValues(alpha: 0.2),
              child: Icon(Icons.autorenew, color: glowColor),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    sub.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    status,
                    style: TextStyle(
                      color: glowColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat.yMMMd().format(sub.nextDueDate),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$symbol${Money.format(sub.amountMinor)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () {
                    context.read<SubscriptionBloc>().add(
                      MarkSubscriptionPaidRequested(sub),
                    );
                    AppToast.success(
                      context,
                      'Marked paid! Expense logged & date updated.',
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.neon.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: AppColors.neon),
                    ),
                    child: const Text(
                      'MARK PAID',
                      style: TextStyle(
                        color: AppColors.neon,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const AppEmptyView(
      icon: Icons.radar,
      title: 'No subscriptions tracking!',
      message: 'Add a bill and Fynx will warn you before it is due.',
    );
  }
}
