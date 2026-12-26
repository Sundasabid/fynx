import 'dart:typed_data';

import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../entities/receipt.dart';
import '../entities/scanned_receipt.dart';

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

  /// Stores the photo and reads the receipt's fields off it.
  ///
  /// One call, because the two halves are useless apart: the extractor reads
  /// the stored photo rather than an upload of its own, so a photo taken once
  /// is sent once however many times it is read.
  ///
  /// The user's categories are not a parameter. The server reads this user's
  /// own list and refuses a category outside it, which a client cannot widen
  /// (audit H4).
  Future<Result<ScannedReceipt>> scanReceipt(String localImagePath);

  /// The bytes of a stored receipt photo, for showing it on screen.
  ///
  /// Fetched through the repository rather than by a URL an image widget
  /// loads itself, because the route is authenticated and the access token
  /// rotates: the one place that knows about tokens stays the HTTP client's
  /// interceptor, and no widget has to be told about them (CLAUDE.md §4).
  Future<Result<Uint8List>> readReceiptImage(String imageReference);
}
