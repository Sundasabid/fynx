import '../../../domain/entities/receipt.dart';

abstract class ReceiptEvent {}

class SaveReceiptRequested extends ReceiptEvent {
  final String receiptId;
  final String imagePath;
  final String merchantName;

  /// In minor units (paise). See [Money].
  final int amountMinor;
  final String category;
  final DateTime dateTime;

  SaveReceiptRequested({
    required this.receiptId,
    required this.imagePath,
    required this.merchantName,
    required this.amountMinor,
    required this.category,
    required this.dateTime,
  });
}

class DeleteReceiptRequested extends ReceiptEvent {
  final ReceiptEntity receipt;

  DeleteReceiptRequested(this.receipt);
}
