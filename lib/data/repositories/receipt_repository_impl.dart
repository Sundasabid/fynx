import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';
import '../../core/pagination/paginated.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/repositories/receipt_repository.dart';
import '../error/firebase_error_mapper.dart';
import '../pagination/firestore_paging.dart';
import '../services/gemini_receipt_processor.dart';
import '../../core/money/money.dart';

class ReceiptRepositoryImpl implements ReceiptRepository {
  ReceiptRepositoryImpl({required this.aiProcessor});

  final GeminiReceiptProcessor aiProcessor;

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> _receipts(String uid) =>
      _firestore.collection('users').doc(uid).collection('receipts');

  /// Throws [UnauthorizedFailure], which `guard` returns as an `Err`.
  ///
  /// A signed-out read used to answer with an empty list and a signed-out
  /// write used to do nothing at all, so a session bug looked exactly like
  /// "you have no data" (audit M6).
  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const UnauthorizedFailure();
    return uid;
  }

  @override
  Future<Result<void>> saveReceipt(ReceiptEntity receipt) =>
      FirebaseErrorMapper.guard(() async {
        await _receipts(_requireUid()).doc(receipt.id).set({
          'id': receipt.id,
          'imagePath': receipt.imagePath,
          'merchantName': receipt.merchantName,
          'amountMinor': receipt.amountMinor,
          'category': receipt.category,
          'dateTime': Timestamp.fromDate(receipt.dateTime),
        });
      });

  @override
  Future<Result<PageResult<ReceiptEntity>>> getReceiptPage(
    PageRequest request,
  ) => FirebaseErrorMapper.guard(() async {
    final collection = _receipts(_requireUid());
    return FirestorePaging.fetch(
      collection: collection,
      orderedQuery: collection.orderBy('dateTime', descending: true),
      request: request,
      parse: _fromDoc,
    );
  });

  @override
  Future<Result<ReceiptEntity?>> getReceiptById(String id) =>
      FirebaseErrorMapper.guard(() async {
        final doc = await _receipts(_requireUid()).doc(id).get();
        final data = doc.data();
        if (!doc.exists || data == null) return null;
        return _fromMap(data, doc.id);
      });

  ReceiptEntity _fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
      _fromMap(doc.data(), doc.id);

  ReceiptEntity _fromMap(Map<String, dynamic> data, String docId) {
    return ReceiptEntity(
      id: data['id'] ?? docId,
      imagePath: data['imagePath'] ?? '',
      merchantName: data['merchantName'] ?? 'Unknown',
      amountMinor: data['amountMinor'] != null
          ? Money.fromJson(data['amountMinor'])
          : Money.fromLegacyMajor(data['amount']),
      category: data['category'] ?? 'others',
      dateTime: (data['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  @override
  Future<Result<void>> deleteReceipt(String id) =>
      FirebaseErrorMapper.guard(() async {
        await _receipts(_requireUid()).doc(id).delete();
      });

  // ---------------------------------------------------------------------------
  // Extraction: Gemini first, on-device ML Kit as a fallback
  // ---------------------------------------------------------------------------

  @override
  Future<Result<Map<String, dynamic>>> extractDetailsWithAI(
    String imagePath,
    List<String> availableCategories,
  ) async {
    try {
      return Ok(
        await aiProcessor.extractReceiptData(imagePath, availableCategories),
      );
    } catch (aiError) {
      // Best effort on-device, so a failed network call still produces
      // something the user can correct by hand.
      final fallback = await _extractOnDevice(imagePath);
      if (fallback != null) return Ok(fallback);

      // Both paths failed. The upstream text goes to debugDetail, never to
      // the user: this used to read "(Details: $e)" on screen (audit H2).
      return Err(
        ServerFailure(
          message: "We couldn't read that receipt. Please enter it manually.",
          debugDetail: 'ai=$aiError',
        ),
      );
    }
  }

  /// Parses whatever ML Kit can read off the image, or null if that fails.
  Future<Map<String, dynamic>?> _extractOnDevice(String imagePath) async {
    try {
      final textResult = await extractTextFromReceipt(imagePath);
      final rawText = textResult.valueOrNull;
      if (rawText == null || rawText.isEmpty) return null;

      final lines = rawText.split('\n');

      // 1. Merchant: look for a business indicator in the first few lines.
      var merchant = 'Unknown Merchant';
      const merchantSuffixes = [
        'LTD',
        'INC',
        'MART',
        'STORE',
        'SHOP',
        'BAKERY',
        'PHARMACY',
        'SUPERVISOR',
        'TEL',
        'MALL',
      ];
      for (var i = 0; i < lines.length && i < 5; i++) {
        final line = lines[i].trim().toUpperCase();
        if (line.length > 3) {
          final hasSuffix = merchantSuffixes.any(line.contains);
          if (hasSuffix || i == 0) {
            merchant = lines[i].trim();
            if (hasSuffix) break;
          }
        }
      }

      // 2. Amount: prefer numbers on a line that names a total.
      var maxAmount = 0.0;
      const totalKeywords = [
        'TOTAL',
        'NET',
        'PAYABLE',
        'AMOUNT',
        'RS',
        'PKR',
        'SUBTOTAL',
      ];
      final keyedNumber = RegExp(r'(\d+[\.,]\d{2})|(\d{3,})');
      for (final line in lines) {
        if (!totalKeywords.any(line.toUpperCase().contains)) continue;
        for (final m in keyedNumber.allMatches(line)) {
          final amtStr = (m.group(1) ?? m.group(2) ?? '0').replaceAll(',', '');
          final amt = double.tryParse(amtStr) ?? 0.0;
          if (amt > maxAmount) maxAmount = amt;
        }
      }

      // 3. Last resort: the largest decimal anywhere on the receipt.
      if (maxAmount == 0.0) {
        for (final m in RegExp(r'(\d+[\.,]\d{2})').allMatches(rawText)) {
          final amt =
              double.tryParse(m.group(1)?.replaceAll(',', '') ?? '0') ?? 0.0;
          if (amt > maxAmount) maxAmount = amt;
        }
      }

      return {
        'merchantName': merchant,
        'totalAmount': maxAmount,
        'category': 'others',
        'date': DateTime.now().toIso8601String().split('T')[0],
        'isFallback': true,
      };
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Google ML Kit (Scanner API)
  // ---------------------------------------------------------------------------

  /// An [Ok] holding null means the user cancelled, which is not a failure.
  @override
  Future<Result<String?>> pickReceiptImage() async {
    // The ML Kit document scanner exists on Android only.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final scanner = DocumentScanner(
          options: DocumentScannerOptions(
            mode: ScannerMode.full,
            isGalleryImport: true,
            pageLimit: 1,
          ),
        );
        final result = await scanner.scanDocument();
        if (result.images.isNotEmpty) return Ok(result.images.first);
        // Cancelled — fall through to image_picker.
      } catch (_) {
        // Scanner unavailable — fall through to image_picker.
      }
    }

    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      return Ok(picked?.path);
    } catch (error) {
      return Err(
        UnknownFailure(debugDetail: 'pickReceiptImage: $error'),
      );
    }
  }

  @override
  Future<Result<String>> extractTextFromReceipt(String imageRef) async {
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await textRecognizer.processImage(
        InputImage.fromFilePath(imageRef),
      );
      return Ok(recognized.text);
    } catch (error) {
      return Err(
        ServerFailure(
          message: "We couldn't read that image. Please try another photo.",
          debugDetail: 'extractTextFromReceipt: $error',
        ),
      );
    } finally {
      await textRecognizer.close();
    }
  }
}
