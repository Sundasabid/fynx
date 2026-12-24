import '../../../core/error/result.dart';
import '../../entities/receipt.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/receipt_repository.dart';
import '../../repositories/transaction_repository.dart';

class DeleteReceiptUseCase {
  DeleteReceiptUseCase({
    required this.receiptRepository,
    required this.transactionRepository,
    required this.budgetRepository,
  });

  final ReceiptRepository receiptRepository;
  final TransactionRepository transactionRepository;
  final BudgetRepository budgetRepository;

  Future<Result<void>> call(ReceiptEntity receipt) async {
    final removed = await receiptRepository.deleteReceipt(receipt.id);
    if (removed case Err(:final failure)) return Err(failure);

    // The linked transaction id is 'tx_<receiptId>' (ReceiptProcessHelper).
    final txRemoved = await transactionRepository.deleteTransaction(
      'tx_${receipt.id}',
    );
    if (txRemoved case Err(:final failure)) return Err(failure);

    // Negative amount subtracts it from the budget's `spent` total.
    return budgetRepository.updateSpentAmount(
      receipt.category,
      -receipt.amount.toDouble(),
    );
  }
}
