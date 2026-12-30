import 'package:equatable/equatable.dart';

import '../../../core/error/failures.dart';
import '../../../domain/entities/scanned_receipt.dart';

/// Where a scan has got to.
enum ScanStage {
  /// Nothing picked yet: the screen offers the camera.
  idle,

  /// A photo is being stored and read.
  working,

  /// The server's reading is back, for the user to correct and confirm.
  review,

  /// The pick, the upload or the reading failed.
  failed,
}

/// One scan, from the camera to a confirmed set of fields.
///
/// This used to be four `setState` fields on the screen — a stage, a local
/// path, a stored reference and an error string — with the repository called
/// from the widget that held them (CLAUDE.md never-ignore rules 3 and 4).
class ScanReceiptState extends Equatable {
  const ScanReceiptState({
    this.stage = ScanStage.idle,
    this.localImagePath,
    this.scanned,
    this.failure,
  });

  final ScanStage stage;

  /// The photo as it sits on this phone, shown while the fields are reviewed.
  ///
  /// The stored copy would be a round trip for a picture that was on screen a
  /// moment ago, so the review stage shows the local file and the saved
  /// receipt carries [ScannedReceipt.imageReference].
  final String? localImagePath;

  /// What the server read off the photo, once it has.
  final ScannedReceipt? scanned;

  final Failure? failure;

  /// The only error text this screen may show (audit H2).
  String? get errorMessage => failure?.userMessage;

  bool get isWorking => stage == ScanStage.working;

  @override
  List<Object?> get props => [stage, localImagePath, scanned, failure];
}
