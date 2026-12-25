/// What the server heard in a voice note.
///
/// Fields the person did not clearly say are null — the review screen leaves
/// those blank rather than guessing on their behalf. Nothing here is written
/// anywhere until they confirm it.
class ExtractedTransaction {
  final String transcript;
  final double? amount;
  final String? merchantOrPayee;

  /// Free-text category guess from the model (e.g. "food", "khana khaana").
  /// Not guaranteed to match one of the user's actual category names —
  /// the review screen clamps it against CategoryBloc's list before use.
  final String? categoryGuess;

  /// Free-text payment method guess (e.g. "easypaisa", "cash").
  /// Clamped against the app's Cash/Card/Online options before use.
  final String? paymentMethodGuess;

  /// 'credit' (money received) or 'debit' (money spent), or null if unclear.
  final String? transactionType;

  /// ISO-ish date string mentioned in the recording, or null (defaults to
  /// today in the review screen).
  final String? dateMentioned;

  final String? notes;

  /// 0.0-1.0. Reflects only the accuracy of the fields that WERE found —
  /// missing fields don't lower this.
  final double confidence;

  const ExtractedTransaction({
    required this.transcript,
    this.amount,
    this.merchantOrPayee,
    this.categoryGuess,
    this.paymentMethodGuess,
    this.transactionType,
    this.dateMentioned,
    this.notes,
    required this.confidence,
  });

  bool get isIncome => transactionType == 'credit';

  factory ExtractedTransaction.fromJson(Map<String, dynamic> json) {
    return ExtractedTransaction(
      transcript: json['transcript'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble(),
      merchantOrPayee: json['merchant_or_payee'] as String?,
      categoryGuess: json['category'] as String?,
      paymentMethodGuess: json['payment_method'] as String?,
      transactionType: json['transaction_type'] as String?,
      dateMentioned: json['date_mentioned'] as String?,
      notes: json['notes'] as String?,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
