import '../../core/error/result.dart';
import '../entities/debt.dart';

abstract class DebtRepository {
  Future<Result<List<DebtEntity>>> getDebts();
  Future<Result<void>> addDebt(DebtEntity debt);
  Future<Result<void>> updateDebt(DebtEntity debt);
  Future<Result<void>> deleteDebt(String id);
}
