import '../../../core/error/result.dart';
import '../../entities/transaction.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/transaction_repository.dart';

/// Saves a transaction and keeps the matching budget's `spent` in step.
///
/// The two writes are still sequential here; audit C5 moves them into one
/// atomic repository write.
class AddTransactionUseCase {
  AddTransactionUseCase(this.transactionRepository, this.budgetRepository);

  final TransactionRepository transactionRepository;
  final BudgetRepository budgetRepository;

  Future<Result<void>> call(TransactionEntity transaction) async {
    final saved = await transactionRepository.addTransaction(transaction);
    if (saved case Err(:final failure)) return Err(failure);

    if (transaction.isIncome) return const Ok(null);

    return budgetRepository.updateSpentAmount(
      transaction.category,
      transaction.amount,
    );
  }
}
