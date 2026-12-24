import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/receipt.dart';

abstract class ReceiptRepository {
  Future<Result<void>> saveReceipt(ReceiptEntity receipt);
  /// One page of receipts, newest first (audit C1).
  Future<Result<PageResult<ReceiptEntity>>> getReceiptPage(PageRequest request);
  Future<Result<void>> deleteReceipt(String id);

  /// Opens the camera or gallery. An [Ok] holding null means the user
  /// cancelled, which is not a failure.
  Future<Result<String?>> pickReceiptImage();

  Future<Result<String>> extractTextFromReceipt(String imageRef);

  Future<Result<Map<String, dynamic>>> extractDetailsWithAI(
    String imagePath,
    List<String> availableCategories,
  );
}
