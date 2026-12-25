import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/repositories/receipt_repository.dart';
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
  const ApiReceiptRepository(
    this._remote, {
    ReceiptScannerDataSource scanner = const ReceiptScannerDataSource(),
  }) : _scanner = scanner;

  final ReceiptRemoteDataSource _remote;
  final ReceiptScannerDataSource _scanner;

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
  Future<Result<Map<String, dynamic>>> extractDetailsWithAI(
    String imagePath,
    List<String> availableCategories,
  ) {
    // `availableCategories` is ignored: the server reads this user's own
    // categories and clamps to them, which a client cannot widen (audit H4).
    // The parameter stays until the Firestore implementation goes.
    return DioErrorMapper.guard(() async {
      // Upload first: the extractor reads the stored image, not an upload of
      // its own, so one photo is sent once however many times it is read.
      final imageUrl = await _remote.uploadImage(imagePath);
      return _remote.extractDetails(imageUrl);
    });
  }
}
