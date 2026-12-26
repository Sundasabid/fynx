import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/error/failures.dart';
import '../../core/network/api_client.dart';
import '../../core/pagination/paginated.dart';
import '../../core/utils/image_compressor.dart';
import '../../domain/entities/scanned_receipt.dart';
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

  /// Uploads the photo and returns the reference to store on the receipt.
  ///
  /// This is the fix for audit H10 — a device path in the database leaves
  /// every receipt image behind on a reinstall, because the path points at a
  /// file only that installation of the app could see. Multipart, so the
  /// bytes do not pass through a base64 string a third larger than the file.
  ///
  /// The photo is shrunk first, on another isolate, and the part carries the
  /// type the file actually is rather than a guess (audit H5).
  Future<String> uploadImage(String localPath) async {
    final image = await ImageCompressor.compress(localPath);

    try {
      final form = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          image.path,
          // Without this dio sends application/octet-stream, which tells the
          // server nothing about what it is storing.
          contentType: DioMediaType.parse(image.mimeType),
          // The temporary copy's name means nothing to anyone. The file the
          // user chose keeps its own.
          filename: image.isTemporary ? 'receipt.jpg' : null,
        ),
      });

      return await _client.post<String>(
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
    } finally {
      // Whether the upload worked or not: the copy has no other purpose, and
      // it is a photo of someone's spending sitting in a shared temp
      // directory.
      await image.dispose();
    }
  }

  /// The bytes of a stored photo.
  ///
  /// The route is authenticated, so this goes through the same client as
  /// everything else and the auth interceptor attaches and refreshes the
  /// token. An image widget pointed at the URL would have to carry a token
  /// of its own and would break silently when it expired.
  Future<Uint8List> imageBytes(String reference) =>
      _client.getBytes('/$reference');

  /// Asks the server to read the receipt's fields off the stored photo.
  ///
  /// The categories are not sent: the server clamps the result to this
  /// user's own categories and validates the amount and the date, rejecting
  /// rather than coercing (audit H4).
  Future<ScannedReceipt> extractDetails(String imageReference) {
    return _client.post<ScannedReceipt>(
      '/ai/receipts/extract',
      body: {'imageUrl': imageReference},
      fromData: (data) => _extraction(data, imageReference),
    );
  }

  static ScannedReceipt _extraction(Object? data, String imageReference) {
    if (data is! Map<String, dynamic>) {
      throw ServerFailure(
        debugDetail: 'extraction was ${data.runtimeType}, not an object',
      );
    }

    return switch (data['status']) {
      'extracted' => _record(
        (data['record'] as Map).cast<String, dynamic>(),
        imageReference,
      ),
      // A photo of something that is not a receipt. The screen asks for
      // another picture rather than showing an error about the model.
      'notATransaction' => throw ValidationFailure(
        message: "That doesn't look like a receipt. Try another photo.",
        debugDetail: 'receipt extraction: not a transaction',
      ),
      'rejected' => throw ValidationFailure(
        message: "We couldn't read the details off that receipt.",
        debugDetail:
            'receipt extraction rejected: '
            '${(data['problems'] as List?)?.join('; ')}',
      ),
      final unknown => throw ServerFailure(
        debugDetail: 'unknown extraction status: $unknown',
      ),
    };
  }

  /// Reads the validated record strictly.
  ///
  /// Every field is one the server promises on an `extracted` answer, so a
  /// missing or mistyped one means the wire format changed — which is worth
  /// a failure, not a zero in an amount field somebody then confirms.
  static ScannedReceipt _record(
    Map<String, dynamic> record,
    String imageReference,
  ) {
    final amountMinor = record['amountMinor'];
    final dateTime = DateTime.tryParse(record['dateTime'] as String? ?? '');

    if (amountMinor is! int || dateTime == null) {
      throw ServerFailure(
        debugDetail: 'extracted receipt was missing an amount or a date',
      );
    }

    return ScannedReceipt(
      imageReference: imageReference,
      merchant: record['merchant'] as String? ?? '',
      category: record['category'] as String? ?? '',
      amountMinor: amountMinor,
      dateTime: dateTime.toLocal(),
    );
  }
}
