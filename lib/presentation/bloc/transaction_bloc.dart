import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../domain/entities/transaction.dart';
import '../../domain/usecases/transaction/add_transaction.dart';
import '../../domain/usecases/transaction/delete_transaction.dart';
import '../../domain/usecases/transaction/get_transactions.dart';
import 'transaction_event.dart';
import 'transaction_state.dart';

class TransactionBloc extends Bloc<TransactionEvent, TransactionState> {
  TransactionBloc({
    required this.addTransaction,
    required this.getTransactions,
    required this.deleteTransaction,
  }) : super(TransactionState.initial()) {
    on<LoadTransactionsRequested>(_onLoadTransactions);
    on<AddTransactionRequested>(_onAddTransaction);
    on<DeleteTransactionRequested>(_onDeleteTransaction);
  }

  final AddTransactionUseCase addTransaction;
  final GetTransactionsUseCase getTransactions;
  final DeleteTransactionUseCase deleteTransaction;

  Future<void> _onLoadTransactions(
    LoadTransactionsRequested event,
    Emitter<TransactionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, addSuccess: false));
    await _reload(emit);
  }

  Future<void> _onAddTransaction(
    AddTransactionRequested event,
    Emitter<TransactionState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, addSuccess: false));

    if (await addTransaction(event.transaction) case Err(:final failure)) {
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

    if (await deleteTransaction(event.transaction) case Err(:final failure)) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }
    await _reload(emit, deleteSuccess: true);
  }

  /// Re-reads the list after any change.
  ///
  /// The repository already converts timeouts and backend errors into a
  /// `Failure`, so there is nothing to catch here and nothing to stringify:
  /// this used to store `e.toString()` straight into state (audit H2).
  Future<void> _reload(
    Emitter<TransactionState> emit, {
    bool addSuccess = false,
    bool deleteSuccess = false,
  }) async {
    switch (await getTransactions()) {
      case Ok(:final List<TransactionEntity> value):
        emit(
          state.copyWith(
            isLoading: false,
            transactions: value,
            addSuccess: addSuccess,
            deleteSuccess: deleteSuccess,
          ),
        );
      case Err(:final Failure failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }
}
