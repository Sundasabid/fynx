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
  final double totalSavedInVaults;

  const VaultState({
    required this.isLoading,
    required this.vaults,
    this.failure,
    required this.totalSavedInVaults,
  });

  factory VaultState.initial() => const VaultState(
        isLoading: false,
        vaults: [],
        totalSavedInVaults: 0.0,
      );

  VaultState copyWith({
    bool? isLoading,
    List<VaultEntity>? vaults,
    Failure? failure,
    double? totalSavedInVaults,
  }) {
    return VaultState(
      isLoading: isLoading ?? this.isLoading,
      vaults: vaults ?? this.vaults,
      failure: failure,
      totalSavedInVaults: totalSavedInVaults ?? this.totalSavedInVaults,
    );
  }

  @override
  List<Object?> get props => [isLoading, vaults, failure, totalSavedInVaults];
}
