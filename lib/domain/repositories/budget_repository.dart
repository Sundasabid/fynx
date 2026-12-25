import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/budget.dart';

abstract class BudgetRepository {
  /// Every budget, capped at [kBoundedCollectionLimit].
  Future<Result<List<BudgetEntity>>> getBudgets();
  Future<Result<void>> saveBudget(BudgetEntity budget);
  Future<Result<void>> updateSpentAmount(String category, int amountMinor);
  Future<Result<void>> deleteBudget(String budgetId);
}
