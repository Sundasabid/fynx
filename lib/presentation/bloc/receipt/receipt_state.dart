import '../../../core/error/failures.dart';
import '../../../domain/entities/receipt.dart';

abstract class ReceiptState {}

class ReceiptInitial extends ReceiptState {}

class ReceiptLoading extends ReceiptState {}

class ReceiptFailure extends ReceiptState {
  ReceiptFailure(this.failure);

  /// What went wrong, as a typed [Failure] rather than exception text.
  final Failure failure;

  /// The only error text the UI may show: short, friendly and free of any
  /// backend detail (audit H2).
  String get message => failure.userMessage;
}

class ReceiptsLoaded extends ReceiptState {
  ReceiptsLoaded(this.receipts);

  final List<ReceiptEntity> receipts;
}
