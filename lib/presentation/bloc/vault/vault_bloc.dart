import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/entities/vault.dart';
import '../../../domain/repositories/vault_repository.dart';
import 'vault_event.dart';
import 'vault_state.dart';

class VaultBloc extends Bloc<VaultEvent, VaultState> {
  VaultBloc({required this.repository}) : super(VaultState.initial()) {
    on<LoadVaultsRequested>(_onLoadVaultsRequested);
    on<AddVaultRequested>(_onAddVaultRequested);
    on<UpdateVaultRequested>(_onUpdateVaultRequested);
    on<DeleteVaultRequested>(_onDeleteVaultRequested);
  }

  final VaultRepository repository;

  Future<void> _onLoadVaultsRequested(
    LoadVaultsRequested event,
    Emitter<VaultState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    switch (await repository.getVaults()) {
      case Ok(:final List<VaultEntity> value):
        emit(
          state.copyWith(
            isLoading: false,
            vaults: value,
            totalSavedInVaultsMinor: value.fold<int>(
              0,
              (total, vault) => total + vault.savedAmountMinor,
            ),
          ),
        );
      case Err(:final failure):
        emit(state.copyWith(isLoading: false, failure: failure));
    }
  }

  Future<void> _onAddVaultRequested(
    AddVaultRequested event,
    Emitter<VaultState> emit,
  ) => _mutate(emit, () => repository.addVault(event.vault));

  Future<void> _onUpdateVaultRequested(
    UpdateVaultRequested event,
    Emitter<VaultState> emit,
  ) => _mutate(emit, () => repository.updateVault(event.vault));

  Future<void> _onDeleteVaultRequested(
    DeleteVaultRequested event,
    Emitter<VaultState> emit,
  ) => _mutate(emit, () => repository.deleteVault(event.id));

  /// Runs a write, then re-reads the list so totals stay in step.
  Future<void> _mutate(
    Emitter<VaultState> emit,
    Future<Result<void>> Function() write,
  ) async {
    if (await write() case Err(:final failure)) {
      emit(state.copyWith(failure: failure));
      return;
    }
    // Said before the reload, so a screen waiting on the write can close on
    // this one emit rather than guessing from the reloaded list (audit H24).
    emit(state.copyWith(actionSuccess: true));
    add(LoadVaultsRequested());
  }
}
