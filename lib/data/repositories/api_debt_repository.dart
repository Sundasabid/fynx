import '../../core/error/result.dart';
import '../../core/network/api_client.dart';
import '../../domain/entities/debt.dart';
import '../../domain/repositories/debt_repository.dart';
import '../datasources/bounded_collection_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/debt_dto.dart';

/// [DebtRepository] over the REST API.
class ApiDebtRepository implements DebtRepository {
  ApiDebtRepository(ApiClient client)
    : _remote = BoundedCollectionDataSource<DebtDto>(
        client: client,
        path: '/debts',
        fromJson: DebtDto.fromJson,
        toJson: (dto) => dto.toJson(),
        idOf: (dto) => dto.id,
      );

  final BoundedCollectionDataSource<DebtDto> _remote;

  @override
  Future<Result<List<DebtEntity>>> getDebts() {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.all();
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<void>> addDebt(DebtEntity debt) =>
      DioErrorMapper.guard(() => _remote.add(DebtDto.fromEntity(debt)));

  @override
  Future<Result<void>> updateDebt(DebtEntity debt) =>
      DioErrorMapper.guard(() => _remote.update(DebtDto.fromEntity(debt)));

  @override
  Future<Result<void>> deleteDebt(String id) =>
      DioErrorMapper.guard(() => _remote.remove(id));
}
