import '../../../core/error/result.dart';
import '../../entities/receipt.dart';
import '../../repositories/receipt_repository.dart';
import '../../repositories/transaction_repository.dart';

/// Removes a receipt and the transaction it created.
///
/// Two repositories, so this is a real use case and not a pass-through: the
/// budget side is no longer here, because the transaction repository writes
/// the deletion and the budget's `spent` together (audit C5).
class DeleteReceiptUseCase {
  DeleteReceiptUseCase({
    required this.receiptRepository,
    required this.transactionRepository,
  });

  final ReceiptRepository receiptRepository;
  final TransactionRepository transactionRepository;

  Future<Result<void>> call(ReceiptEntity receipt) async {
    final removed = await receiptRepository.deleteReceipt(receipt.id);
    if (removed case Err(:final failure)) return Err(failure);

    // The linked transaction id is 'tx_<receiptId>' (ReceiptProcessHelper),
    // and a receipt is always an expense, so its whole amount goes back to
    // the category's budget.
    return transactionRepository.deleteTransaction(
      transactionId: 'tx_${receipt.id}',
      category: receipt.category,
      budgetImpact: receipt.amount.toDouble(),
    );
  }
}
