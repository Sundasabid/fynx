import 'package:equatable/equatable.dart';
import '../../domain/entities/transaction.dart';
import 'transaction_state.dart';

/// Base class for all transaction-related events
abstract class TransactionEvent extends Equatable {
  const TransactionEvent();

  @override
  List<Object?> get props => [];
}

/// Fired when History page opens
/// or when list needs to be refreshed
class LoadTransactionsRequested extends TransactionEvent {
  const LoadTransactionsRequested({
    this.windowDays = TransactionState.defaultWindowDays,
  });

  /// How far back to load. A screen that needs more than the default says
  /// so here rather than reaching for the whole collection.
  final int windowDays;

  @override
  List<Object?> get props => [windowDays];
}

/// Fired when user presses "Save Expense"
class AddTransactionRequested extends TransactionEvent {
  final TransactionEntity transaction;

  const AddTransactionRequested(this.transaction);

  @override
  List<Object?> get props => [transaction];
}

/// Fired when user deletes a transaction
class DeleteTransactionRequested extends TransactionEvent {
  final TransactionEntity transaction;

  const DeleteTransactionRequested(this.transaction);

  @override
  List<Object?> get props => [transaction];
}
