import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/failures.dart';
import '../../../core/error/result.dart';
import '../../../domain/entities/receipt.dart';
import '../../../domain/repositories/receipt_repository.dart';

/// One receipt, loaded by id for the `/receipts/:id` route.
class ReceiptDetailState {
  const ReceiptDetailState({
    this.isLoading = true,
    this.receipt,
    this.failure,
    this.isMissing = false,
  });

  final bool isLoading;
  final ReceiptEntity? receipt;
  final Failure? failure;

  /// The id is well formed and the server answered, but there is no such
  /// receipt — deleted on another device, or a stale deep link. Kept apart
  /// from a failure, because retrying will not bring it back.
  final bool isMissing;

  /// The only error text this screen may show (audit H2).
  String? get errorMessage =>
      isMissing ? 'That receipt is no longer here.' : failure?.userMessage;
}

/// Loads the receipt behind a deep link.
///
/// The screen used to do this from its own `initState`, with
/// `context.read<ReceiptRepository>()` inside the widget and three `setState`
/// fields (CLAUDE.md never-ignore rules 3 and 4).
class ReceiptDetailCubit extends Cubit<ReceiptDetailState> {
  ReceiptDetailCubit({required this.receiptRepository, required this.receiptId})
    : super(const ReceiptDetailState());

  final ReceiptRepository receiptRepository;
  final String receiptId;

  /// Reads the receipt. Safe to call again from a Retry button.
  Future<void> load() async {
    if (!state.isLoading) emit(const ReceiptDetailState());

    final result = await receiptRepository.getReceiptById(receiptId);
    if (isClosed) return;

    switch (result) {
      case Ok(:final value) when value != null:
        emit(ReceiptDetailState(isLoading: false, receipt: value));
      case Ok():
        emit(const ReceiptDetailState(isLoading: false, isMissing: true));
      case Err(:final failure):
        emit(ReceiptDetailState(isLoading: false, failure: failure));
    }
  }
}
