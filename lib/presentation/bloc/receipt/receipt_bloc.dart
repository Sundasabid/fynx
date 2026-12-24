import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/entities/receipt.dart';
import 'receipt_event.dart';
import 'receipt_state.dart';

import '../../../domain/usecases/receipt/get_receipts.dart';
import '../../../domain/usecases/receipt/save_receipt.dart';
import '../../../domain/usecases/receipt/delete_receipt.dart';

class ReceiptBloc extends Bloc<ReceiptEvent, ReceiptState> {
  final GetReceipts getReceipts;
  final SaveReceipt saveReceipt;
  final DeleteReceiptUseCase deleteReceipt;

  ReceiptBloc({
    required this.getReceipts,
    required this.saveReceipt,
    required this.deleteReceipt,
  }) : super(ReceiptInitial()) {
    on<GetReceiptsRequested>(_onGetReceipts);
    on<SaveReceiptRequested>(_onSaveReceipt);
    on<DeleteReceiptRequested>(_onDeleteReceipt);
  }

  Future<void> _onGetReceipts(
    GetReceiptsRequested event,
    Emitter<ReceiptState> emit,
  ) async {
    emit(ReceiptLoading());
    await _emitGallery(emit);
  }

  Future<void> _onSaveReceipt(
    SaveReceiptRequested event,
    Emitter<ReceiptState> emit,
  ) async {
    emit(ReceiptLoading());

    final saved = await saveReceipt(
      ReceiptEntity(
        id: event.receiptId,
        imagePath: event.imagePath,
        merchantName: event.merchantName,
        amount: event.amount,
        category: event.category,
        dateTime: event.dateTime,
      ),
    );

    if (saved case Err(:final failure)) {
      emit(ReceiptFailure(failure));
      return;
    }

    // Reload the gallery so the new receipt shows up immediately.
    await _emitGallery(emit);
  }

  Future<void> _onDeleteReceipt(
    DeleteReceiptRequested event,
    Emitter<ReceiptState> emit,
  ) async {
    emit(ReceiptLoading());

    if (await deleteReceipt(event.receipt) case Err(:final failure)) {
      emit(ReceiptFailure(failure));
      return;
    }

    await _emitGallery(emit);
  }

  /// Re-reads the gallery after any change.
  ///
  /// The repository already turns timeouts and backend errors into a
  /// `Failure`, so there is nothing to catch here and nothing to stringify:
  /// this used to emit `e.toString()` straight to the screen (audit H2).
  Future<void> _emitGallery(Emitter<ReceiptState> emit) async {
    switch (await getReceipts()) {
      case Ok(:final value):
        emit(ReceiptsLoaded(value));
      case Err(:final failure):
        emit(ReceiptFailure(failure));
    }
  }
}
