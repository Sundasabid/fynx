import '../../../core/error/failures.dart';
import 'package:equatable/equatable.dart';
import '../../../domain/entities/budget.dart';

class BudgetState extends Equatable {
  final List<BudgetEntity> budgets;
  final bool isLoading;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;
  final bool isSaved;

  const BudgetState({
    this.budgets = const [],
    this.isLoading = false,
    this.failure,
    this.isSaved = false,
  });

  factory BudgetState.initial() => const BudgetState();

  BudgetState copyWith({
    List<BudgetEntity>? budgets,
    bool? isLoading,
    Failure? failure,
    bool? isSaved,
  }) {
    return BudgetState(
      budgets: budgets ?? this.budgets,
      isLoading: isLoading ?? this.isLoading,
      failure: failure,
      isSaved: isSaved ?? this.isSaved,
    );
  }

  @override
  List<Object?> get props => [budgets, isLoading, failure, isSaved];
}
