import '../../core/error/result.dart';
import '../../core/network/api_client.dart';
import '../../domain/entities/vault.dart';
import '../../domain/repositories/vault_repository.dart';
import '../datasources/bounded_collection_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/vault_dto.dart';

/// [VaultRepository] over the REST API.
class ApiVaultRepository implements VaultRepository {
  ApiVaultRepository(ApiClient client)
    : _remote = BoundedCollectionDataSource<VaultDto>(
        client: client,
        path: '/vaults',
        fromJson: VaultDto.fromJson,
        toJson: (dto) => dto.toJson(),
        idOf: (dto) => dto.id,
      );

  final BoundedCollectionDataSource<VaultDto> _remote;

  @override
  Future<Result<List<VaultEntity>>> getVaults() {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.all();
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<void>> addVault(VaultEntity vault) =>
      DioErrorMapper.guard(() => _remote.add(VaultDto.fromEntity(vault)));

  @override
  Future<Result<void>> updateVault(VaultEntity vault) =>
      DioErrorMapper.guard(() => _remote.update(VaultDto.fromEntity(vault)));

  @override
  Future<Result<void>> deleteVault(String id) =>
      DioErrorMapper.guard(() => _remote.remove(id));
}
