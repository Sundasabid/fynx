import '../../../core/error/result.dart';
import '../../entities/forwarded_sms.dart';
import '../../repositories/budget_repository.dart';
import '../../repositories/forwarded_sms_repository.dart';
import '../../repositories/transaction_repository.dart';

class DeleteForwardedSmsUseCase {
  DeleteForwardedSmsUseCase({
    required this.forwardedSmsRepository,
    required this.transactionRepository,
    required this.budgetRepository,
  });

  final ForwardedSmsRepository forwardedSmsRepository;
  final TransactionRepository transactionRepository;
  final BudgetRepository budgetRepository;

  Future<Result<void>> call(ForwardedSmsEntity record) async {
    final removed = await forwardedSmsRepository.deleteForwardedSms(record.id);
    if (removed case Err(:final failure)) return Err(failure);

    final txId = record.transactionId;
    if (txId == null) return const Ok(null);

    final txRemoved = await transactionRepository.deleteTransaction(txId);
    if (txRemoved case Err(:final failure)) return Err(failure);

    if (record.isIncome != false || record.amount == null) {
      return const Ok(null);
    }
    return budgetRepository.updateSpentAmount(
      record.category ?? 'Others',
      -record.amount!,
    );
  }
}
