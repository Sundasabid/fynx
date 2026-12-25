import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/result.dart';
import '../../../domain/entities/receipt.dart';
import '../../../domain/usecases/receipt/delete_receipt.dart';
import '../../../domain/usecases/receipt/save_receipt.dart';
import 'receipt_event.dart';
import 'receipt_state.dart';

/// Saves and deletes receipts.
///
/// It does not hold the gallery's rows: those are paged by a
/// `PaginatedListCubit<ReceiptEntity>` on the gallery screen, which reloads
/// whenever this emits [ReceiptSaved] (audit C1).
class ReceiptBloc extends Bloc<ReceiptEvent, ReceiptState> {
  ReceiptBloc({required this.saveReceipt, required this.deleteReceipt})
    : super(ReceiptInitial()) {
    on<SaveReceiptRequested>(_onSaveReceipt);
    on<DeleteReceiptRequested>(_onDeleteReceipt);
  }

  final SaveReceipt saveReceipt;
  final DeleteReceiptUseCase deleteReceipt;

  Future<void> _onSaveReceipt(
    SaveReceiptRequested event,
    Emitter<ReceiptState> emit,
  ) async {
    emit(ReceiptSaving());

    final saved = await saveReceipt(
      ReceiptEntity(
        id: event.receiptId,
        imagePath: event.imagePath,
        merchantName: event.merchantName,
        amountMinor: event.amountMinor,
        category: event.category,
        dateTime: event.dateTime,
      ),
    );

    // The repository already turns timeouts and backend errors into a
    // `Failure`, so there is nothing to catch here and nothing to stringify:
    // this used to emit `e.toString()` straight to the screen (audit H2).
    switch (saved) {
      case Ok():
        emit(ReceiptSaved());
      case Err(:final failure):
        emit(ReceiptFailure(failure));
    }
  }

  Future<void> _onDeleteReceipt(
    DeleteReceiptRequested event,
    Emitter<ReceiptState> emit,
  ) async {
    emit(ReceiptSaving());

    switch (await deleteReceipt(event.receipt)) {
      case Ok():
        emit(ReceiptSaved());
      case Err(:final failure):
        emit(ReceiptFailure(failure));
    }
  }
}
