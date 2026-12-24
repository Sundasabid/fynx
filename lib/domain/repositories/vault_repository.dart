import '../../core/error/result.dart';
import '../entities/vault.dart';

abstract class VaultRepository {
  Future<Result<List<VaultEntity>>> getVaults();
  Future<Result<void>> addVault(VaultEntity vault);
  Future<Result<void>> updateVault(VaultEntity vault);
  Future<Result<void>> deleteVault(String id);
}
