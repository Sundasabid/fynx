import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/repositories/receipt_repository.dart';
import 'scan_receipt_state.dart';

/// Runs one receipt scan: open the camera, store the photo, read its fields.
///
/// The screen used to do all of this itself, from an `onPressed`, with
/// `context.read<ReceiptRepository>()` inside the widget. Two costs beyond the
/// layering rule. A second tap on "Snap Receipt" while the first scan was in
/// flight started a second one, and the only way to test any of it was to
/// drive a camera through a widget.
class ScanReceiptCubit extends Cubit<ScanReceiptState> {
  ScanReceiptCubit({required this._receiptRepository})
    : super(const ScanReceiptState());

  final ReceiptRepository _receiptRepository;

  /// Picks a photo and reads it.
  ///
  /// Does nothing while a scan is already running, so an impatient second tap
  /// cannot open a second camera or start a second upload.
  Future<void> scan() async {
    if (state.isWorking) return;

    final String imagePath;
    switch (await _receiptRepository.pickReceiptImage()) {
      case Ok(:final value):
        // A null or empty path means the user backed out of the camera, which
        // is not a failure: the screen stays as it was.
        if (value == null || value.isEmpty) return;
        imagePath = value;
      case Err(:final failure):
        if (isClosed) return;
        emit(ScanReceiptState(stage: ScanStage.failed, failure: failure));
        return;
    }

    if (isClosed) return;
    emit(ScanReceiptState(stage: ScanStage.working, localImagePath: imagePath));

    // One call: the extractor reads the stored photo, so a photo taken once is
    // uploaded once however many times it is read.
    final result = await _receiptRepository.scanReceipt(imagePath);
    if (isClosed) return;

    switch (result) {
      case Ok(:final value):
        emit(
          ScanReceiptState(
            stage: ScanStage.review,
            localImagePath: imagePath,
            scanned: value,
          ),
        );
      case Err(:final failure):
        emit(
          ScanReceiptState(
            stage: ScanStage.failed,
            localImagePath: imagePath,
            failure: failure,
          ),
        );
    }
  }
}
