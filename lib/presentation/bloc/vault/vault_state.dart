import '../../../core/error/failures.dart';
import 'package:equatable/equatable.dart';
import '../../../../domain/entities/vault.dart';

class VaultState extends Equatable {
  final bool isLoading;
  final List<VaultEntity> vaults;

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure? failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String? get errorMessage => failure?.userMessage;

  /// In minor units (paise). See [Money].
  final int totalSavedInVaultsMinor;

  /// True on the one emit that follows a write the server accepted.
  ///
  /// A screen that moves money needs to know the write landed before it
  /// closes. Fund Vault used to close on the line after it dispatched, so a
  /// deposit that failed looked exactly like one that worked (audit H24).
  final bool actionSuccess;

  const VaultState({
    required this.isLoading,
    required this.vaults,
    this.failure,
    required this.totalSavedInVaultsMinor,
    this.actionSuccess = false,
  });

  factory VaultState.initial() => const VaultState(
    isLoading: false,
    vaults: [],
    totalSavedInVaultsMinor: 0,
  );

  VaultState copyWith({
    bool? isLoading,
    List<VaultEntity>? vaults,
    Failure? failure,
    int? totalSavedInVaultsMinor,
    bool? actionSuccess,
  }) {
    return VaultState(
      isLoading: isLoading ?? this.isLoading,
      vaults: vaults ?? this.vaults,
      failure: failure,
      totalSavedInVaultsMinor:
          totalSavedInVaultsMinor ?? this.totalSavedInVaultsMinor,
      // Not `?? this.actionSuccess`: like the failure above, it belongs to
      // the one write that raised it and must not survive the next emit.
      actionSuccess: actionSuccess ?? false,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    vaults,
    failure,
    totalSavedInVaultsMinor,
    actionSuccess,
  ];
}
