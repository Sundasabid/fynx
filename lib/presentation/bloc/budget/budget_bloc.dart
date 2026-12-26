import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/repositories/budget_repository.dart';
import 'budget_event.dart';
import 'budget_state.dart';

class BudgetBloc extends Bloc<BudgetEvent, BudgetState> {
  BudgetBloc({required this.budgetRepository}) : super(BudgetState.initial()) {
    on<LoadBudgetsRequested>(_onLoadBudgets);
    on<SaveBudgetRequested>(_onSaveBudget);
    on<DeleteBudgetRequested>(_onDeleteBudget);
  }

  final BudgetRepository budgetRepository;

  Future<void> _onLoadBudgets(
    LoadBudgetsRequested event,
    Emitter<BudgetState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, isSaved: false));
    switch (await budgetRepository.getBudgets()) {
      case Ok(:final value):
        emit(state.copyWith(isLoading: false, budgets: value));
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onSaveBudget(
    SaveBudgetRequested event,
    Emitter<BudgetState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, isSaved: false));
    if (await budgetRepository.saveBudget(event.budget) case Err(
      :final failure,
    )) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }
    switch (await budgetRepository.getBudgets()) {
      case Ok(:final value):
        emit(state.copyWith(isLoading: false, budgets: value, isSaved: true));
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onDeleteBudget(
    DeleteBudgetRequested event,
    Emitter<BudgetState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    if (await budgetRepository.deleteBudget(event.budgetId) case Err(
      :final failure,
    )) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }
    switch (await budgetRepository.getBudgets()) {
      case Ok(:final value):
        emit(state.copyWith(isLoading: false, budgets: value));
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }
}
