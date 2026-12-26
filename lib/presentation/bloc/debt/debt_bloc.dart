import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/entities/debt.dart';
import '../../../domain/repositories/debt_repository.dart';
import 'debt_event.dart';
import 'debt_state.dart';

class DebtBloc extends Bloc<DebtEvent, DebtState> {
  DebtBloc({required this.repository}) : super(DebtState.initial()) {
    on<LoadDebtsRequested>(_onLoadDebts);
    on<AddDebtRequested>(_onAddDebt);
    on<UpdateDebtRequested>(_onUpdateDebt);
    on<DeleteDebtRequested>(_onDeleteDebt);
  }

  final DebtRepository repository;

  Future<void> _onLoadDebts(
    LoadDebtsRequested event,
    Emitter<DebtState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, addSuccess: false));
    await _reload(emit);
  }

  Future<void> _onAddDebt(
    AddDebtRequested event,
    Emitter<DebtState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, addSuccess: false));
    await _mutate(emit, () => repository.addDebt(event.debt), addSuccess: true);
  }

  Future<void> _onUpdateDebt(
    UpdateDebtRequested event,
    Emitter<DebtState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    await _mutate(emit, () => repository.updateDebt(event.debt));
  }

  Future<void> _onDeleteDebt(
    DeleteDebtRequested event,
    Emitter<DebtState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    await _mutate(emit, () => repository.deleteDebt(event.id));
  }

  /// Runs a write, then refreshes the list, stopping at the first failure.
  Future<void> _mutate(
    Emitter<DebtState> emit,
    Future<Result<void>> Function() write, {
    bool addSuccess = false,
  }) async {
    if (await write() case Err(:final failure)) {
      emit(state.copyWith(isLoading: false, failure: failure));
      return;
    }
    await _reload(emit, addSuccess: addSuccess);
  }

  Future<void> _reload(
    Emitter<DebtState> emit, {
    bool addSuccess = false,
  }) async {
    switch (await repository.getDebts()) {
      case Ok(:final List<DebtEntity> value):
        emit(
          state.copyWith(
            isLoading: false,
            debts: value,
            addSuccess: addSuccess,
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }
}
