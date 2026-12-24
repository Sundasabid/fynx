import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/receipt.dart';

abstract class ReceiptRepository {
  Future<Result<void>> saveReceipt(ReceiptEntity receipt);
  /// One page of receipts, newest first (audit C1).
  Future<Result<PageResult<ReceiptEntity>>> getReceiptPage(PageRequest request);
  /// One receipt, for the detail route, which is reached by id.
  ///
  /// Routes carry the id, never the object (CLAUDE.md §8, §11), so a deep
  /// link into a receipt works and the screen does not depend on whoever
  /// opened it already holding the entity. An [Ok] holding null means there
  /// is no such receipt.
  Future<Result<ReceiptEntity?>> getReceiptById(String id);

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
