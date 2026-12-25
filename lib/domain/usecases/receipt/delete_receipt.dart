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

    // The linked transaction id is 'tx_<receiptId>' (ReceiptProcessHelper).
    // How much goes back to which budget is the server's to work out from
    // the row it is deleting — this use case only knows the receipt.
    return transactionRepository.deleteTransaction('tx_${receipt.id}');
  }
}
