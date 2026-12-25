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

    // Income, or an amount the parser never found, leaves the budget alone.
    final refundMinor =
        record.isIncome == false ? (record.amountMinor ?? 0) : 0;

    return transactionRepository.deleteTransaction(
      transactionId: txId,
      category: record.category ?? 'Others',
      budgetImpactMinor: refundMinor,
    );
  }
}
