import 'package:equatable/equatable.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/transaction.dart';

/// Single immutable state for [TransactionBloc].
///
/// Deliberately does NOT hold the whole ledger. It used to, and the
/// dashboard, insights, analytics, the co-pilot and the credit score all
/// read from that one list, so every cold start downloaded and parsed every
/// transaction the user had ever made (audit C1). What it holds now is a
/// bounded recent window; the full history is paged on its own screen.
class TransactionState extends Equatable {
  const TransactionState({
    required this.isLoading,
    required this.recentTransactions,
    required this.windowDays,
    required this.failure,
    required this.addSuccess,
    required this.deleteSuccess,
  });

  factory TransactionState.initial() => const TransactionState(
    isLoading: false,
    recentTransactions: [],
    windowDays: defaultWindowDays,
    failure: null,
    addSuccess: false,
    deleteSuccess: false,
  );

  /// How far back the recent window reaches by default.
  ///
  /// Ninety days covers everything that reads this: the dashboard's current
  /// month, the insight engine's month-over-month comparisons, the
  /// co-pilot's repeat-payment detection and the credit score's 30-day
  /// activity measure.
  static const int defaultWindowDays = 90;

  final bool isLoading;

  /// Transactions from the last [windowDays] days, newest first.
  final List<TransactionEntity> recentTransactions;

  /// The length of the window the rows above came from.
  final int windowDays;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// Used by AddExpensePage and History to know when to navigate or refresh.
  final bool addSuccess;
  final bool deleteSuccess;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;

  /// The oldest moment the rows above can come from.
  DateTime get windowStart =>
      DateTime.now().subtract(Duration(days: windowDays));

  TransactionState copyWith({
    bool? isLoading,
    List<TransactionEntity>? recentTransactions,
    int? windowDays,
    Failure? failure,
    bool? addSuccess,
    bool? deleteSuccess,
  }) {
    return TransactionState(
      isLoading: isLoading ?? this.isLoading,
      recentTransactions: recentTransactions ?? this.recentTransactions,
      windowDays: windowDays ?? this.windowDays,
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
    recentTransactions,
    windowDays,
    failure,
    addSuccess,
    deleteSuccess,
  ];
}
