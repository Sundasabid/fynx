import 'package:equatable/equatable.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/transaction.dart';

/// Single immutable state for [TransactionBloc].
class TransactionState extends Equatable {
  const TransactionState({
    required this.isLoading,
    required this.transactions,
    required this.failure,
    required this.addSuccess,
    required this.deleteSuccess,
  });

  factory TransactionState.initial() => const TransactionState(
    isLoading: false,
    transactions: [],
    failure: null,
    addSuccess: false,
    deleteSuccess: false,
  );

  final bool isLoading;
  final List<TransactionEntity> transactions;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// Used by AddExpensePage and History to know when to navigate or refresh.
  final bool addSuccess;
  final bool deleteSuccess;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;

  TransactionState copyWith({
    bool? isLoading,
    List<TransactionEntity>? transactions,
    Failure? failure,
    bool? addSuccess,
    bool? deleteSuccess,
  }) {
    return TransactionState(
      isLoading: isLoading ?? this.isLoading,
      transactions: transactions ?? this.transactions,
      // Not `?? this.failure`: a failure belongs to the one action that
      // raised it and must not survive the next emit.
      failure: failure,
      addSuccess: addSuccess ?? false,
      deleteSuccess: deleteSuccess ?? false,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    transactions,
    failure,
    addSuccess,
    deleteSuccess,
  ];
}
