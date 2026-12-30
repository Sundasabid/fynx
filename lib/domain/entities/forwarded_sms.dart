import 'package:equatable/equatable.dart';

/// Outcome of running a forwarded SMS through the AI parser.
enum ForwardedSmsStatus {
  /// Read, and logged as a transaction.
  parsed,

  /// Read, and waiting for the person to approve it.
  ///
  /// Nothing has reached the ledger or the balance yet. This is what an
  /// automatically captured message becomes under
  /// `SmsCaptureMode.askFirst`: the AI's reading of somebody's own money
  /// should not change their balance before they have seen it (audit M14).
  pendingApproval,

  /// Looked at, and not a transaction. An advert, an OTP, a balance alert.
  notTransaction,

  /// The parser could not read it.
  failed,
}

/// A record of an SMS the user manually forwarded/pasted into Fynx,
/// together with whatever the AI parser made of it. Kept so the user
/// can review what was submitted and what transaction (if any) it produced.
class ForwardedSmsEntity extends Equatable {
  final String id;
  final String rawText;
  final ForwardedSmsStatus status;
  final String? merchantName;

  /// What the parser read off the SMS, in minor units (paise).
  final int? amountMinor;
  final String? category;
  final bool? isIncome;
  final DateTime dateTime;

  /// Set once the parsed data is confirmed and saved as a transaction.
  final String? transactionId;

  const ForwardedSmsEntity({
    required this.id,
    required this.rawText,
    required this.status,
    required this.dateTime,
    this.merchantName,
    this.amountMinor,
    this.category,
    this.isIncome,
    this.transactionId,
  });

  ForwardedSmsEntity copyWith({
    ForwardedSmsStatus? status,
    String? merchantName,
    int? amountMinor,
    String? category,
    bool? isIncome,
    String? transactionId,
  }) {
    return ForwardedSmsEntity(
      id: id,
      rawText: rawText,
      dateTime: dateTime,
      status: status ?? this.status,
      merchantName: merchantName ?? this.merchantName,
      amountMinor: amountMinor ?? this.amountMinor,
      category: category ?? this.category,
      isIncome: isIncome ?? this.isIncome,
      transactionId: transactionId ?? this.transactionId,
    );
  }

  @override
  List<Object?> get props => [
    id,
    rawText,
    status,
    merchantName,
    amountMinor,
    category,
    isIncome,
    dateTime,
    transactionId,
  ];
}
