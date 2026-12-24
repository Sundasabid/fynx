import '../../../core/error/result.dart';
import '../../entities/receipt.dart';
import '../../repositories/receipt_repository.dart';

class SaveReceipt {
  SaveReceipt(this.repository);

  final ReceiptRepository repository;

  Future<Result<void>> call(ReceiptEntity receipt) =>
      repository.saveReceipt(receipt);
}
