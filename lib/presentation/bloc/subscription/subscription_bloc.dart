import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../core/error/result.dart';
import '../../../core/services/notification_service.dart';
import '../../../domain/entities/subscription.dart';
import '../../../domain/entities/transaction.dart';
import '../../../domain/repositories/subscription_repository.dart';
import '../../../domain/repositories/transaction_repository.dart';
import 'subscription_event.dart';
import 'subscription_state.dart';
import 'package:penny/core/money/money.dart';

class SubscriptionBloc extends Bloc<SubscriptionEvent, SubscriptionState> {
  SubscriptionBloc({
    required this.repository,
    required this.transactionRepository,
    required this.notificationService,
  }) : super(SubscriptionState.initial()) {
    on<LoadSubscriptionsRequested>(_onLoadSubscriptions);
    on<AddSubscriptionRequested>(_onAddSubscription);
    on<DeleteSubscriptionRequested>(_onDeleteSubscription);
    on<MarkSubscriptionPaidRequested>(_onMarkSubscriptionPaid);
  }

  final SubscriptionRepository repository;
  final TransactionRepository transactionRepository;
  final NotificationService notificationService;

  Future<void> _onLoadSubscriptions(
    LoadSubscriptionsRequested event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    await _reload(emit);
  }

  Future<void> _onAddSubscription(
    AddSubscriptionRequested event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, actionSuccess: false));

    if (await repository.addSubscription(event.subscription) case Err(
      :final failure,
    )) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }

    await notificationService.scheduleBillReminder(
      id: event.subscription.id.hashCode,
      title: 'Upcoming Bill: ${event.subscription.name}',
      body: _dueSoonBody(event.subscription.amountMinor),
      scheduledDate: event.subscription.nextDueDate,
    );

    await _reload(emit, actionSuccess: true);
  }

  Future<void> _onDeleteSubscription(
    DeleteSubscriptionRequested event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));

    if (await repository.deleteSubscription(event.id) case Err(
      :final failure,
    )) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }

    await notificationService.cancelReminder(event.id.hashCode);
    await _reload(emit);
  }

  Future<void> _onMarkSubscriptionPaid(
    MarkSubscriptionPaidRequested event,
    Emitter<SubscriptionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    final sub = event.subscription;

    // 1. Log the payment as a transaction.
    final tx = TransactionEntity.manualExpense(
      id: const Uuid().v4(),
      merchant: '${sub.name} (Subscription)',
      amountMinor: sub.amountMinor,
      category: sub.category,
      dateTime: DateTime.now(),
      paymentMethod: 'Auto-Pay',
    );
    if (await transactionRepository.addTransaction(tx) case Err(
      :final failure,
    )) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }

    // 2. Roll the due date forward one cycle.
    final nextDue = switch (sub.cycle) {
      BillingCycle.monthly => DateTime(
        sub.nextDueDate.year,
        sub.nextDueDate.month + 1,
        sub.nextDueDate.day,
      ),
      BillingCycle.yearly => DateTime(
        sub.nextDueDate.year + 1,
        sub.nextDueDate.month,
        sub.nextDueDate.day,
      ),
      BillingCycle.weekly => sub.nextDueDate.add(const Duration(days: 7)),
    };

    // 3. Save it.
    final updatedSub = sub.copyWith(nextDueDate: nextDue);
    if (await repository.updateSubscription(updatedSub) case Err(
      :final failure,
    )) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }

    // 4. Move the reminder with it.
    await notificationService.cancelReminder(sub.id.hashCode);
    await notificationService.scheduleBillReminder(
      id: updatedSub.id.hashCode,
      title: 'Upcoming Bill: ${updatedSub.name}',
      body: _dueSoonBody(updatedSub.amountMinor),
      scheduledDate: updatedSub.nextDueDate,
    );

    await _reload(emit);
  }

  String _dueSoonBody(int amountMinor) =>
      r'Your $'
      '${Money.format(amountMinor)} bill is due soon.';

  /// Re-reads the list, soonest due date first.
  Future<void> _reload(
    Emitter<SubscriptionState> emit, {
    bool actionSuccess = false,
  }) async {
    switch (await repository.getSubscriptions()) {
      case Ok(:final List<SubscriptionEntity> value):
        final items = [...value]
          ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
        emit(
          state.copyWith(
            isLoading: false,
            subscriptions: items,
            actionSuccess: actionSuccess,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }
}
