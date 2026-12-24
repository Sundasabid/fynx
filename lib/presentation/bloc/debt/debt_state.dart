import '../../../core/error/failures.dart';
import 'package:equatable/equatable.dart';
import '../../../domain/entities/debt.dart';

class DebtState extends Equatable {
  final List<DebtEntity> debts;
  final bool isLoading;
  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;
  final bool addSuccess;

  const DebtState({
    required this.debts,
    required this.isLoading,
    this.failure,
    required this.addSuccess,
  });

  factory DebtState.initial() {
    return const DebtState(
      debts: [],
      isLoading: false,
      addSuccess: false,
    );
  }

  DebtState copyWith({
    List<DebtEntity>? debts,
    bool? isLoading,
    Failure? failure,
    bool? addSuccess,
  }) {
    return DebtState(
      debts: debts ?? this.debts,
      isLoading: isLoading ?? this.isLoading,
      failure: failure,
      addSuccess: addSuccess ?? this.addSuccess,
    );
  }

  @override
  List<Object?> get props => [debts, isLoading, failure, addSuccess];
}
