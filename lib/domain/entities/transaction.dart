import 'package:equatable/equatable.dart';

/// Where the transaction came from.
/// Where a transaction came from.
///
/// `ai` means the chat assistant proposed it and the user approved it. It is
/// kept distinct from `manual` so such a row stays identifiable after the
/// fact, however ordinary it looks once it is in the ledger (audit C2).
enum TransactionSource { manual, receipt, sms, voice, ai }

/// Core business object used by Bloc & UseCases
class TransactionEntity extends Equatable {
  final String id;

  /// Merchant / payee name (manual: user-entered, receipt: parsed)
  final String merchant;

  /// Your app's spend category label (e.g., Grocery, Transport, Dining, etc.)
  final String category;

  /// What it cost, in minor units (paise). See [Money].
  final int amountMinor;

  /// Transaction timestamp
  final DateTime dateTime;

  /// e.g., Cash, Card, Bank, Wallet, etc.
  final String paymentMethod;

  /// Where it came from (manual / receipt / sms)
  final TransactionSource source;

  /// true = income, false = expense
  final bool isIncome;

  /// Link to a receipt (only for receipt-sourced transactions)
  final String? receiptId;

  /// Link to a forwarded SMS record (only for sms-sourced transactions)
  final String? smsRecordId;

  /// Link to the voice-note record this came from, for voice-sourced
  /// transactions only. The recording itself is never stored: it goes to the
  /// extraction endpoint and is deleted from the phone straight after.
  final String? voiceRecordId;

  const TransactionEntity({
    required this.id,
    required this.merchant,
    required this.category,
    required this.amountMinor,
    required this.dateTime,
    required this.paymentMethod,
    required this.isIncome,
    required this.source,
    this.receiptId,
    this.smsRecordId,
    this.voiceRecordId,
  });

  /// How much this transaction adds to its category budget's `spentMinor`.
  ///
  /// Income never counts against a spending budget. The rule lives here, in
  /// the domain, so every backend adapter applies the same one when it
  /// writes the transaction and the budget together (audit C5).
  int get budgetImpactMinor => isIncome ? 0 : amountMinor;

  // ---------------------------------------------------------------------------
  // FACTORY HELPERS (Manual + Receipt)
  // ---------------------------------------------------------------------------

  /// Manual entry (Expense)
  factory TransactionEntity.manualExpense({
    required String id,
    required String merchant,
    required String category,
    required int amountMinor,
    required DateTime dateTime,
    required String paymentMethod,
  }) {
    return TransactionEntity(
      id: id,
      merchant: merchant,
      category: category,
      amountMinor: amountMinor,
      dateTime: dateTime,
      paymentMethod: paymentMethod,
      isIncome: false,
      source: TransactionSource.manual,
      receiptId: null,
    );
  }

  /// Manual entry (Income)
  factory TransactionEntity.manualIncome({
    required String id,
    required String merchant,
    required String category,
    required int amountMinor,
    required DateTime dateTime,
    required String paymentMethod,
  }) {
    return TransactionEntity(
      id: id,
      merchant: merchant,
      category: category,
      amountMinor: amountMinor,
      dateTime: dateTime,
      paymentMethod: paymentMethod,
      isIncome: true,
      source: TransactionSource.manual,
      receiptId: null,
    );
  }

  /// Receipt scan (Expense)
  factory TransactionEntity.receiptExpense({
    required String id,
    required String merchant,
    required String category,
    required int amountMinor,
    required DateTime dateTime,
    required String paymentMethod,
    required String receiptId,
  }) {
    return TransactionEntity(
      id: id,
      merchant: merchant,
      category: category,
      amountMinor: amountMinor,
      dateTime: dateTime,
      paymentMethod: paymentMethod,
      isIncome: false,
      source: TransactionSource.receipt,
      receiptId: receiptId,
    );
  }

  /// Receipt scan (Income) - uncommon, but supported if you ever need it.
  factory TransactionEntity.receiptIncome({
    required String id,
    required String merchant,
    required String category,
    required int amountMinor,
    required DateTime dateTime,
    required String paymentMethod,
    required String receiptId,
  }) {
    return TransactionEntity(
      id: id,
      merchant: merchant,
      category: category,
      amountMinor: amountMinor,
      dateTime: dateTime,
      paymentMethod: paymentMethod,
      isIncome: true,
      source: TransactionSource.receipt,
      receiptId: receiptId,
    );
  }

  /// SMS imported (Expense)
  factory TransactionEntity.smsExpense({
    required String id,
    required String merchant,
    required String category,
    required int amountMinor,
    required DateTime dateTime,
    required String paymentMethod,
    String? smsRecordId,
  }) {
    return TransactionEntity(
      id: id,
      merchant: merchant,
      category: category,
      amountMinor: amountMinor,
      dateTime: dateTime,
      paymentMethod: paymentMethod,
      isIncome: false,
      source: TransactionSource.sms,
      receiptId: null,
      smsRecordId: smsRecordId,
    );
  }

  /// SMS imported (Income)
  factory TransactionEntity.smsIncome({
    required String id,
    required String merchant,
    required String category,
    required int amountMinor,
    required DateTime dateTime,
    required String paymentMethod,
    String? smsRecordId,
  }) {
    return TransactionEntity(
      id: id,
      merchant: merchant,
      category: category,
      amountMinor: amountMinor,
      dateTime: dateTime,
      paymentMethod: paymentMethod,
      isIncome: true,
      source: TransactionSource.sms,
      receiptId: null,
      smsRecordId: smsRecordId,
    );
  }

  // ---------------------------------------------------------------------------
  // COPY WITH
  // ---------------------------------------------------------------------------

  TransactionEntity copyWith({
    String? id,
    String? merchant,
    String? category,
    int? amountMinor,
    DateTime? dateTime,
    String? paymentMethod,
    TransactionSource? source,
    bool? isIncome,
    String? receiptId,
    String? smsRecordId,
    String? voiceRecordId,
  }) {
    return TransactionEntity(
      id: id ?? this.id,
      merchant: merchant ?? this.merchant,
      category: category ?? this.category,
      amountMinor: amountMinor ?? this.amountMinor,
      dateTime: dateTime ?? this.dateTime,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      isIncome: isIncome ?? this.isIncome,
      source: source ?? this.source,
      receiptId: receiptId ?? this.receiptId,
      smsRecordId: smsRecordId ?? this.smsRecordId,
      voiceRecordId: voiceRecordId ?? this.voiceRecordId,
    );
  }

  @override
  List<Object?> get props => [
    id,
    merchant,
    category,
    amountMinor,
    dateTime,
    paymentMethod,
    isIncome,
    source,
    receiptId,
    smsRecordId,
    voiceRecordId,
  ];
}
