import 'package:dio/dio.dart';

import '../../core/error/failures.dart';
import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../models/page_envelope.dart';
import '../models/receipt_dto.dart';

/// HTTP calls for receipts.
///
/// The camera and the on-device OCR are not here: they are the device's job
/// and live in [ReceiptScannerDataSource].
class ReceiptRemoteDataSource {
  const ReceiptRemoteDataSource(this._client);

  final ApiClient _client;

  Future<PageResult<ReceiptDto>> page(PageRequest request) {
    return _client.get(
      '/receipts',
      query: {'cursor': request.cursor, 'limit': request.limit},
      fromData: (data) => PageEnvelope.read(data, ReceiptDto.fromJson),
    );
  }

  /// One receipt, or null when there is no such receipt.
  ///
  /// The detail route carries an id, so this is the read that makes a deep
  /// link into a receipt work (CLAUDE.md §11).
  Future<ReceiptDto?> byId(String id) {
    return _client.get(
      '/receipts/$id',
      fromData: (data) => data == null
          ? null
          : ReceiptDto.fromJson(data as Map<String, dynamic>),
    );
  }

  Future<void> save(ReceiptDto dto) =>
      _client.send('/receipts', body: dto.toJson());

  Future<void> remove(String id) =>
      _client.send('/receipts/$id', method: 'DELETE');

  /// Uploads the image and returns the durable URL to store on the receipt.
  ///
  /// This is the fix for audit H10 — a device path in the database leaves
  /// every receipt image behind on a reinstall. Multipart, so the bytes do
  /// not pass through a base64 string the size of the file.
  Future<String> uploadImage(String localPath) async {
    final form = FormData.fromMap({
      'image': await MultipartFile.fromFile(localPath),
    });

    return _client.post<String>(
      '/receipts/images',
      body: form,
      fromData: (data) {
        final url = data is Map ? data['url'] : null;
        if (url is! String || url.isEmpty) {
          throw ServerFailure(debugDetail: 'upload returned no url');
        }
        return url;
      },
    );
  }

  /// Asks the server to read the receipt's fields off the uploaded image.
  ///
  /// The categories are not sent: the server clamps the result to this
  /// user's own categories and validates the amount and the date, rejecting
  /// rather than coercing (audit H4). That validation does not exist on the
  /// app's receipt path today, which is a live bug this endpoint closes.
  Future<Map<String, dynamic>> extractDetails(String imageUrl) {
    return _client.post<Map<String, dynamic>>(
      '/ai/receipts/extract',
      body: {'imageUrl': imageUrl},
      fromData: _extraction,
    );
  }

  static Map<String, dynamic> _extraction(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'extraction was ${data.runtimeType}, not an object',
      );
    }

    return switch (data['status']) {
      'extracted' => (data['record'] as Map).cast<String, dynamic>(),
      // A photo of something that is not a receipt. The screen asks for
      // another picture rather than showing an error about the model.
      'notATransaction' => throw ValidationFailure(
        message: "That doesn't look like a receipt. Try another photo.",
        debugDetail: 'receipt extraction: not a transaction',
      ),
      'rejected' => throw ValidationFailure(
        message: "We couldn't read the details off that receipt.",
        debugDetail: 'receipt extraction rejected: '
            '${(data['problems'] as List?)?.join('; ')}',
      ),
      final unknown => throw ServerFailure(
        debugDetail: 'unknown extraction status: $unknown',
      ),
    };
  }
}
