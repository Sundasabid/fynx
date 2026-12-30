import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../core/error/result.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/currency_helper.dart';
import '../../../domain/entities/subscription.dart';
import '../../../domain/entities/transaction.dart';
import '../../../domain/entities/user.dart';
import '../../../domain/repositories/auth_repository.dart';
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
    required this.authRepository,
  }) : super(SubscriptionState.initial()) {
    on<LoadSubscriptionsRequested>(_onLoadSubscriptions);
    on<AddSubscriptionRequested>(_onAddSubscription);
    on<DeleteSubscriptionRequested>(_onDeleteSubscription);
    on<MarkSubscriptionPaidRequested>(_onMarkSubscriptionPaid);

    _userSubscription = authRepository.user.listen((user) {
      _currencySymbol = CurrencyHelper.getSymbol(user.currency ?? 'PKR');
    });
  }

  final SubscriptionRepository repository;
  final TransactionRepository transactionRepository;
  final NotificationService notificationService;
  final AuthRepository authRepository;

  StreamSubscription<UserEntity>? _userSubscription;

  /// The currency the reminder is written in.
  ///
  /// A bill reminder fires days later with no widget and no context in
  /// sight, so the symbol is kept here, the way the insight bloc keeps it.
  /// It used to be a hardcoded dollar sign, so every account — the default
  /// is rupees — was told its bill was for `$1,150.00` (audit H18).
  String _currencySymbol = CurrencyHelper.getSymbol('PKR');

  @override
  Future<void> close() {
    _userSubscription?.cancel();
    return super.close();
  }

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
    // actionSuccess has to go false first: a listener watching for it
    // would otherwise see the flag left standing by the last action and
    // report this one done before it had begun.
    emit(state.copyWith(isLoading: true, actionSuccess: false));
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

    // 2. Roll the due date forward one cycle, and save it. The rule lives
    // on the entity, which holds the day to the length of its month.
    final updatedSub = sub.copyWith(nextDueDate: sub.nextCycleDueDate);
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

    // The screen waits on this before it says the payment was logged.
    await _reload(emit, actionSuccess: true);
  }

  String _dueSoonBody(int amountMinor) =>
      'Your ${Money.format(amountMinor, symbol: _currencySymbol)} bill is '
      'due soon.';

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
