import '../../../core/error/result.dart';
import '../../repositories/receipt_repository.dart';

class ProcessOcr {
  const ProcessOcr(this.repository);

  final ReceiptRepository repository;

  Future<Result<String>> call(String imageRef) =>
      repository.extractTextFromReceipt(imageRef);
}
