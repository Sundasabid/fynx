import '../../core/error/result.dart';
import '../../domain/entities/budget.dart';
import '../../domain/repositories/budget_repository.dart';
import '../datasources/budget_remote_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/budget_dto.dart';

/// [BudgetRepository] over the REST API.
class ApiBudgetRepository implements BudgetRepository {
  const ApiBudgetRepository(this._remote);

  final BudgetRemoteDataSource _remote;

  @override
  Future<Result<List<BudgetEntity>>> getBudgets() {
    return DioErrorMapper.guard(() async {
      final rows = await _remote.all();
      return [for (final dto in rows) dto.toEntity()];
    });
  }

  @override
  Future<Result<void>> saveBudget(BudgetEntity budget) {
    return DioErrorMapper.guard(
      () => _remote.save(BudgetDto.fromEntity(budget)),
    );
  }

  @override
  Future<Result<void>> updateSpentAmount(String category, int amountMinor) {
    return DioErrorMapper.guard(() => _remote.setSpent(category, amountMinor));
  }

  @override
  Future<Result<void>> deleteBudget(String budgetId) {
    return DioErrorMapper.guard(() => _remote.remove(budgetId));
  }
}
