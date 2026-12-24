import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/vault.dart';

abstract class VaultRepository {
  /// Every vault, newest first, capped at [kBoundedCollectionLimit].
  Future<Result<List<VaultEntity>>> getVaults();
  Future<Result<void>> addVault(VaultEntity vault);
  Future<Result<void>> updateVault(VaultEntity vault);
  Future<Result<void>> deleteVault(String id);
}
