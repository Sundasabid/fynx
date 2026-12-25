import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error/result.dart';
import '../../domain/repositories/transaction_repository.dart';
import 'transaction_event.dart';
import 'transaction_state.dart';

/// Owns writes, and a bounded recent window for the screens that summarise
/// spending.
///
/// The full history is not here: `TransactionHistoryPage` pages it through
/// `PaginatedListCubit` instead (audit C1).
class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  TransactionBloc({required this.repository})
    : super(TransactionState.initial()) {
    on<LoadTransactionsRequested>(_onLoadTransactions);
    on<AddTransactionRequested>(_onAddTransaction);
    on<DeleteTransactionRequested>(_onDeleteTransaction);
  }

  /// The transaction and its budget's `spent` are written together by the
  /// repository, so there is nothing for a use case to orchestrate here
  /// (audit C5).
  final TransactionRepository repository;

  Future<void> _onLoadTransactions(
    LoadTransactionsRequested event,
    Emitter<TransactionState> emit,
  ) async {
    emit(
      state.copyWith(
        isLoading: true,
        addSuccess: false,
        windowDays: event.windowDays,
      ),
    );
    await _reload(emit);
  }

  Future<void> _onAddTransaction(
    AddTransactionRequested event,
    Emitter<TransactionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, addSuccess: false));

    if (await repository.addTransaction(event.transaction)
        case Err(:final failure)) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }
    await _reload(emit, addSuccess: true);
  }

  Future<void> _onDeleteTransaction(
    DeleteTransactionRequested event,
    Emitter<TransactionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, addSuccess: false));

    final tx = event.transaction;
    if (await repository.deleteTransaction(
          transactionId: tx.id,
          category: tx.category,
          budgetImpactMinor: tx.budgetImpactMinor,
        )
        case Err(:final failure)) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }
    await _reload(emit, deleteSuccess: true);
  }

  /// Re-reads the recent window after any change.
  ///
  /// The repository already converts timeouts and backend errors into a
  /// `Failure`, so there is nothing to catch here and nothing to stringify:
  /// this used to store `e.toString()` straight into state (audit H2).
  Future<void> _reload(
    Emitter<TransactionState> emit, {
    bool addSuccess = false,
    bool deleteSuccess = false,
  }) async {
    final now = DateTime.now();
    final window = await repository.getTransactionsBetween(
      from: now.subtract(Duration(days: state.windowDays)),
      to: now,
    );

    switch (window) {
      case Ok(:final value):
        emit(
          state.copyWith(
            isLoading: false,
            recentTransactions: value,
            addSuccess: addSuccess,
            deleteSuccess: deleteSuccess,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }
}
