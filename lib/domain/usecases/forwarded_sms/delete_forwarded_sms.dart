import '../../repositories/forwarded_sms_repository.dart';
import '../../repositories/transaction_repository.dart';
import '../../repositories/budget_repository.dart';
import '../../entities/forwarded_sms.dart';

class DeleteForwardedSmsUseCase {
  final ForwardedSmsRepository forwardedSmsRepository;
  final TransactionRepository transactionRepository;
  final BudgetRepository budgetRepository;

  DeleteForwardedSmsUseCase({
    required this.forwardedSmsRepository,
    required this.transactionRepository,
    required this.budgetRepository,
  });

  Future<void> call(ForwardedSmsEntity record) async {
    await forwardedSmsRepository.deleteForwardedSms(record.id);

    if (record.transactionId != null) {
      await transactionRepository.deleteTransaction(record.transactionId!);
      if (record.isIncome == false && record.amount != null) {
        await budgetRepository.updateSpentAmount(
          record.category ?? 'Others',
          -record.amount!,
        );
      }
    }
  }
}
