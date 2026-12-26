class ReceiptEntity {
  final String id;
  final String imagePath;
  final String merchantName;

  /// The receipt total, in minor units (paise). See [Money].
  final int amountMinor;
  final String category;
  final DateTime dateTime;

  const ReceiptEntity({
    required this.id,
    required this.imagePath,
    required this.merchantName,
    required this.amountMinor,
    required this.category,
    required this.dateTime,
  });
}
