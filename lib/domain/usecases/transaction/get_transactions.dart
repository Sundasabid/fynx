import '../../../core/error/result.dart';
import '../../entities/transaction.dart';
import '../../repositories/transaction_repository.dart';

class GetTransactionsUseCase {
  GetTransactionsUseCase(this.repository);

  final TransactionRepository repository;

  Future<Result<List<TransactionEntity>>> call() => repository.getTransactions();
}
