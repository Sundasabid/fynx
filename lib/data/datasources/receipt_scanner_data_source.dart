import 'package:flutter/foundation.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/error/failures.dart';
import '../../core/error/result.dart';

/// The parts of receipt capture that belong to the device, not a backend:
/// the camera, the gallery and on-device OCR.
///
/// These stay local whichever backend the app talks to, so they live in one
/// place that both repository implementations use rather than being copied
/// into each (BACKEND_CONTRACT.md §2.5).
class ReceiptScannerDataSource {
  const ReceiptScannerDataSource();

  /// A receipt image's local path, or null when the user backed out.
  ///
  /// Backing out is not a failure: it is the commonest thing to do with a
  /// camera you opened by mistake.
  Future<Result<String?>> pickImage() async {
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
        imageQuality: 85,
        // A receipt is text on paper: 2000px on the long edge reads fine and
        // is a fraction of a modern phone camera's 12 MP output, which
        // matters both for the OCR pass and for the eventual upload over
        // someone's mobile data (audit H5, CLAUDE.md §1).
        maxWidth: 2000,
        maxHeight: 2000,
      );
      return Ok(picked?.path);
    } catch (error) {
      return Err(UnknownFailure(debugDetail: 'pickReceiptImage: $error'));
    }
  }

  /// Reads the text off a receipt image, on the device.
  ///
  /// On-device rather than a server round trip: it works with no signal, it
  /// costs nothing per scan, and the image never leaves the phone for this
  /// step.
  Future<Result<String>> extractText(String imageRef) async {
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
      // Closed whichever way it went: the recognizer holds a native handle,
      // and leaking one per scan is a leak per receipt (never-ignore
      // rule 12).
      await textRecognizer.close();
    }
  }
}
