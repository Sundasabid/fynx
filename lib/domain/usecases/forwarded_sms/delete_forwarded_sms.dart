import '../../../core/error/result.dart';
import '../../entities/forwarded_sms.dart';
import '../../repositories/forwarded_sms_repository.dart';
import '../../repositories/transaction_repository.dart';

/// Removes a forwarded SMS record and the transaction it created.
///
/// Two repositories, so this is a real use case and not a pass-through: the
/// budget side is no longer here, because the transaction repository writes
/// the deletion and the budget's `spent` together (audit C5).
class DeleteForwardedSmsUseCase {
  DeleteForwardedSmsUseCase({
    required this.forwardedSmsRepository,
    required this.transactionRepository,
  });

  final ForwardedSmsRepository forwardedSmsRepository;
  final TransactionRepository transactionRepository;

  Future<Result<void>> call(ForwardedSmsEntity record) async {
    final removed = await forwardedSmsRepository.deleteForwardedSms(record.id);
    if (removed case Err(:final failure)) return Err(failure);

    final txId = record.transactionId;
    if (txId == null) return const Ok(null);

    // Whether anything goes back to a budget, and to which one, is read off
    // the stored transaction. This used to be worked out here from the SMS
    // record, which meant guessing a category when the parser had not found
    // one — the fallback was a literal 'Others'.
    return transactionRepository.deleteTransaction(txId);
  }
}
