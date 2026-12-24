import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../../../domain/entities/transaction.dart';
import '../../../domain/repositories/transaction_repository.dart';

/// Transactions for one explicit date range.
///
/// Analytics and Export both work on a range the user picks, which is wider
/// than `TransactionBloc`'s recent window but still bounded — they used to
/// read the entire collection through the shared bloc instead (audit C1).
class TransactionRangeCubit extends Cubit<TransactionRangeState> {
  TransactionRangeCubit({required this.repository})
    : super(const TransactionRangeState());

  final TransactionRepository repository;

  /// Loads [from]..[to]. Call again when the user changes the range.
  Future<void> load({required DateTime from, required DateTime to}) async {
    if (state.isLoading) return;
    emit(state.copyWith(isLoading: true, failure: null));

    switch (await repository.getTransactionsBetween(from: from, to: to)) {
      case Ok(:final value):
        emit(
          TransactionRangeState(
            transactions: value,
            from: from,
            to: to,
            isLoading: false,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }
}

class TransactionRangeState extends Equatable {
  const TransactionRangeState({
    this.transactions = const [],
    this.from,
    this.to,
    this.isLoading = false,
    this.failure,
  });

  /// Rows inside [from]..[to], newest first.
  final List<TransactionEntity> transactions;
  final DateTime? from;
  final DateTime? to;
  final bool isLoading;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show (audit H2).
  String? get errorMessage => failure?.userMessage;

  /// Whether the rows on hand already cover [start]..[end].
  bool covers(DateTime start, DateTime end) =>
      from != null &&
      to != null &&
      !from!.isAfter(start) &&
      !to!.isBefore(end);

  TransactionRangeState copyWith({
    List<TransactionEntity>? transactions,
    DateTime? from,
    DateTime? to,
    bool? isLoading,
    Failure? failure,
  }) {
    return TransactionRangeState(
      transactions: transactions ?? this.transactions,
      from: from ?? this.from,
      to: to ?? this.to,
      isLoading: isLoading ?? this.isLoading,
      // Not `?? this.failure`: an error belongs to the one load that raised
      // it and must not survive the next emit.
      failure: failure,
    );
  }

  @override
  List<Object?> get props => [transactions, from, to, isLoading, failure];
}
