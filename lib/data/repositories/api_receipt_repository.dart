import 'dart:typed_data';

import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/entities/scanned_receipt.dart';
import '../../domain/repositories/receipt_repository.dart';
import '../datasources/receipt_image_cache.dart';
import '../datasources/receipt_remote_data_source.dart';
import '../datasources/receipt_scanner_data_source.dart';
import '../error/dio_error_mapper.dart';
import '../models/receipt_dto.dart';

/// [ReceiptRepository] over the REST API.
///
/// Two data sources, because a receipt is half device and half backend: the
/// camera and the OCR stay on the phone whatever the backend is, and the
/// record, the image and the AI extraction go over HTTP.
class ApiReceiptRepository implements ReceiptRepository {
  ApiReceiptRepository(
    this._remote, {
    this._scanner = const ReceiptScannerDataSource(),
    ReceiptImageCache? images,
  }) : _images = images ?? ReceiptImageCache();

  final ReceiptRemoteDataSource _remote;
  final ReceiptScannerDataSource _scanner;

  /// Fetched photos, so the gallery and the detail screen do not each fetch
  /// the same picture. It used to live inside the `ReceiptPhoto` widget,
  /// which made a cache policy part of a widget's private state and had the
  /// two screens cache separately (audit H11).
  ///
  /// Emptied when the session ends — `di.dart` holds the same instance and
  /// clears it there, because a receipt photo is a record of what someone
  /// bought (CLAUDE.md §4).
  ///
  /// Deleting one receipt does not evict its photo: the reference is a
  /// server-chosen storage path, not the receipt's id, so `deleteReceipt`
  /// has nothing to look it up by. The cache is bounded and in memory only,
  /// and nothing can display a receipt that is no longer in the list.
  final ReceiptImageCache _images;

  @override
  Future<Result<PageResult<ReceiptEntity>>> getReceiptPage(
    PageRequest request,
  ) {
    return DioErrorMapper.guard(() async {
      final page = await _remote.page(request);
      return PageResult<ReceiptEntity>(
        items: [for (final dto in page.items) dto.toEntity()],
        nextCursor: page.nextCursor,
      );
    });
  }

  @override
  Future<Result<ReceiptEntity?>> getReceiptById(String id) {
    return DioErrorMapper.guard(() async {
      final dto = await _remote.byId(id);
      return dto?.toEntity();
    });
  }

  @override
  Future<Result<void>> saveReceipt(ReceiptEntity receipt) {
    return DioErrorMapper.guard(
      () => _remote.save(ReceiptDto.fromEntity(receipt)),
    );
  }

  @override
  Future<Result<void>> deleteReceipt(String id) =>
      DioErrorMapper.guard(() => _remote.remove(id));

  // --------------------------------------------------------- device ---

  @override
  Future<Result<String?>> pickReceiptImage() => _scanner.pickImage();

  @override
  Future<Result<String>> extractTextFromReceipt(String imageRef) =>
      _scanner.extractText(imageRef);

  @override
  Future<Result<ScannedReceipt>> scanReceipt(String localImagePath) {
    return DioErrorMapper.guard(() async {
      // Upload first: the extractor reads the stored photo, not an upload of
      // its own, so one photo is sent once however many times it is read —
      // and the reference comes back whether or not the extraction then
      // finds a receipt in it.
      final reference = await _remote.uploadImage(localImagePath);
      return _remote.extractDetails(reference);
    });
  }

  @override
  Future<Result<Uint8List>> readReceiptImage(String imageReference) {
    final cached = _images.get(imageReference);
    if (cached != null) return Future.value(Ok(cached));

    return DioErrorMapper.guard(() async {
      final bytes = await _remote.imageBytes(imageReference);
      _images.put(imageReference, bytes);
      return bytes;
    });
  }
}
