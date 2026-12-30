import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../config/themes/app_colors.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../core/widgets/feedback/screen_state_views.dart';
import '../../../domain/entities/subscription.dart';
import '../../bloc/subscription/subscription_bloc.dart';
import '../../bloc/subscription/subscription_event.dart';
import '../../bloc/subscription/subscription_state.dart';
import 'widgets/subscription_due_row.dart';
import 'widgets/subscription_summary_card.dart';

class SubscriptionRadarPage extends StatefulWidget {
  const SubscriptionRadarPage({super.key});

  @override
  State<SubscriptionRadarPage> createState() => _SubscriptionRadarPageState();
}

class _SubscriptionRadarPageState extends State<SubscriptionRadarPage> {
  /// The bill whose payment is being written, if any.
  ///
  /// Marking a bill paid logs an expense and moves the due date on, so two
  /// taps used to log it twice. Nothing on the screen can be marked while
  /// this is set, and the screen says nothing about the payment until the
  /// bloc says whether it landed (audit H37).
  String? _marking;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      context.read<SubscriptionBloc>().add(LoadSubscriptionsRequested());

  void _markPaid(SubscriptionEntity subscription) {
    if (_marking != null) return;
    setState(() => _marking = subscription.id);
    context.read<SubscriptionBloc>().add(
      MarkSubscriptionPaidRequested(subscription),
    );
  }

  void _onState(BuildContext context, SubscriptionState state) {
    if (_marking == null) return;

    if (state.actionSuccess) {
      setState(() => _marking = null);
      AppToast.success(context, 'Payment logged. The next date has moved on.');
      return;
    }

    final error = state.errorMessage;
    if (error != null) {
      setState(() => _marking = null);
      AppToast.error(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Subscription Radar',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
      ),
      body: BlocConsumer<SubscriptionBloc, SubscriptionState>(
        listener: _onState,
        builder: (context, state) {
          if (state.isLoading && state.subscriptions.isEmpty) {
            return const AppLoadingView(label: 'Loading subscriptions');
          }

          // Retry used to be missing here too (audit H8).
          final error = state.errorMessage;
          if (error != null && state.subscriptions.isEmpty) {
            return AppErrorView(message: error, onRetry: _load);
          }

          return _Radar(
            subscriptions: state.subscriptions,
            marking: _marking,
            onMarkPaid: _markPaid,
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.neon,
        tooltip: 'Track a new bill',
        onPressed: () => context.push(Routes.addSubscription),
        child: const Icon(Icons.add_alert, color: Colors.white),
      ),
    );
  }
}

class _Radar extends StatelessWidget {
  const _Radar({
    required this.subscriptions,
    required this.marking,
    required this.onMarkPaid,
  });

  final List<SubscriptionEntity> subscriptions;
  final String? marking;
  final ValueChanged<SubscriptionEntity> onMarkPaid;

  @override
  Widget build(BuildContext context) {
    // A Column with the header fixed above an Expanded list used to
    // overflow at a large system font: the header grows with the font and
    // the list cannot give it the room (audit M12/M13). The header scrolls
    // with the rows now, so there is nothing left to overflow.
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: SubscriptionSummaryCard(
            totalMonthlyMinor: SubscriptionEntity.totalMonthlyMinor(
              subscriptions,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        if (subscriptions.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: true,
            child: AppEmptyView(
              icon: Icons.radar,
              title: 'No subscriptions tracking!',
              message: 'Add a bill and Fynx will warn you before it is due.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            sliver: SliverList.builder(
              itemCount: subscriptions.length,
              itemBuilder: (context, index) {
                final subscription = subscriptions[index];
                return SubscriptionDueRow(
                  // Rows move as soon as one is paid, because the list is
                  // sorted by due date (CLAUDE.md §1).
                  key: ValueKey(subscription.id),
                  subscription: subscription,
                  isMarking: marking == subscription.id,
                  onMarkPaid: marking == null
                      ? () => onMarkPaid(subscription)
                      : null,
                );
              },
            ),
          ),
      ],
    );
  }
}
