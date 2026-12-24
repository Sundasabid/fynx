import '../../../core/error/result.dart';
import '../../entities/transaction.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/transaction_repository.dart';

/// Deletes a transaction and reverts its effect on the budget's `spent`.
///
/// The two writes are still sequential here; audit C5 moves them into one
/// atomic repository write.
class DeleteTransactionUseCase {
  DeleteTransactionUseCase(this.transactionRepository, this.budgetRepository);

  final TransactionRepository transactionRepository;
  final BudgetRepository budgetRepository;

  Future<Result<void>> call(TransactionEntity transaction) async {
    final deleted = await transactionRepository.deleteTransaction(
      transaction.id,
    );
    if (deleted case Err(:final failure)) return Err(failure);

    if (transaction.isIncome) return const Ok(null);

    return budgetRepository.updateSpentAmount(
      transaction.category,
      -transaction.amount,
    );
  }
}
