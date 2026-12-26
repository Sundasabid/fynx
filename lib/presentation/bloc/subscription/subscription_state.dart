import '../../../core/error/failures.dart';
import 'package:equatable/equatable.dart';
import '../../../domain/entities/subscription.dart';

class SubscriptionState extends Equatable {
  final bool isLoading;
  final List<SubscriptionEntity> subscriptions;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;
  final bool actionSuccess;

  const SubscriptionState({
    required this.isLoading,
    required this.subscriptions,
    this.failure,
    required this.actionSuccess,
  });

  factory SubscriptionState.initial() {
    return const SubscriptionState(
      isLoading: false,
      subscriptions: [],
      failure: null,
      actionSuccess: false,
    );
  }

  SubscriptionState copyWith({
    bool? isLoading,
    List<SubscriptionEntity>? subscriptions,
    Failure? failure,
    bool? actionSuccess,
  }) {
    return SubscriptionState(
      isLoading: isLoading ?? this.isLoading,
      subscriptions: subscriptions ?? this.subscriptions,
      failure: failure,
      actionSuccess: actionSuccess ?? this.actionSuccess,
    );
  }

  @override
  List<Object?> get props => [isLoading, subscriptions, failure, actionSuccess];
}
