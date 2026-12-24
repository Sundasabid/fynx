import '../../../core/error/result.dart';
import '../../entities/receipt.dart';
import '../../repositories/receipt_repository.dart';

class GetReceipts {
  const GetReceipts(this.repository);

  final ReceiptRepository repository;

  Future<Result<List<ReceiptEntity>>> call() => repository.getReceipts();
}
