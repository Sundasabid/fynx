import '../../../core/error/result.dart';
import '../../repositories/receipt_repository.dart';

class ScanReceipt {
  const ScanReceipt(this.repository);

  final ReceiptRepository repository;

  /// Opens camera / gallery and returns a reference (file path) to the
  /// captured image. An [Ok] holding null means the user cancelled.
  Future<Result<String?>> call() => repository.pickReceiptImage();
}
