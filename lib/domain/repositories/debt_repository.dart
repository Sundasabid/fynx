import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/debt.dart';

abstract class DebtRepository {
  /// Every debt, newest first, capped at [kBoundedCollectionLimit].
  Future<Result<List<DebtEntity>>> getDebts();

  Future<Result<void>> addDebt(DebtEntity debt);
  Future<Result<void>> updateDebt(DebtEntity debt);
  Future<Result<void>> deleteDebt(String id);
}
