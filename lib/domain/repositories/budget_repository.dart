import '../../core/error/result.dart';
import '../entities/budget.dart';

abstract class BudgetRepository {
  Future<Result<List<BudgetEntity>>> getBudgets();
  Future<Result<void>> saveBudget(BudgetEntity budget);
  Future<Result<void>> updateSpentAmount(String category, double amount);
  Future<Result<void>> deleteBudget(String budgetId);
}
