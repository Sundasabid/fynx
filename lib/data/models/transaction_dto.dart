import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/transaction.dart';

part 'transaction_dto.freezed.dart';
part 'transaction_dto.g.dart';

/// A transaction as the API sends and receives it.
///
/// Separate from [TransactionEntity] on purpose (CLAUDE.md §5): this one
/// knows about JSON, UTC strings and wire enum spellings, and the entity
/// knows about `budgetImpactMinor` and the factory helpers the app builds
/// with. Keeping them apart is what lets the wire format change without the
/// domain noticing.
@freezed
abstract class TransactionDto with _$TransactionDto {
  const factory TransactionDto({
    required String id,
    required String merchant,
    required String category,

    /// Paise. Never a decimal, on the wire or in the database
    /// (BACKEND_CONTRACT.md §1.5).
    required int amountMinor,

    /// UTC, ISO-8601 with `Z`. Converted to local time for display only.
    required DateTime dateTime,
    required String paymentMethod,
    @JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson)
    required TransactionSource source,
    required bool isIncome,
    String? receiptId,
    String? smsRecordId,
    String? voiceRecordId,
  }) = _TransactionDto;

  const TransactionDto._();

  factory TransactionDto.fromJson(Map<String, dynamic> json) =>
      _$TransactionDtoFromJson(json);

  /// The entity the rest of the app uses.
  TransactionEntity toEntity() => TransactionEntity(
    id: id,
    merchant: merchant,
    category: category,
    amountMinor: amountMinor,
    // Always stored as UTC. A screen converts for display; nothing below the
    // presentation layer ever holds a local time, or the same instant would
    // land in two different months depending on who asked.
    dateTime: dateTime.toUtc(),
    paymentMethod: paymentMethod,
    isIncome: isIncome,
    source: source,
    receiptId: receiptId,
    smsRecordId: smsRecordId,
    voiceRecordId: voiceRecordId,
  );

  /// The body for `POST /transactions`.
  ///
  /// `budgetImpactMinor` is deliberately absent: the server computes it from
  /// `isIncome` and `amountMinor` and must not trust a client-sent figure
  /// (BACKEND_CONTRACT.md §2.2).
  factory TransactionDto.fromEntity(TransactionEntity entity) => TransactionDto(
    id: entity.id,
    merchant: entity.merchant,
    category: entity.category,
    amountMinor: entity.amountMinor,
    dateTime: entity.dateTime.toUtc(),
    paymentMethod: entity.paymentMethod,
    isIncome: entity.isIncome,
    source: entity.source,
    receiptId: entity.receiptId,
    smsRecordId: entity.smsRecordId,
    voiceRecordId: entity.voiceRecordId,
  );
}

/// The enum's own name, lowerCamelCase — `manual`, not
/// `"TransactionSource.manual"` (BACKEND_CONTRACT.md §1.6).
String _sourceToJson(TransactionSource source) => source.name;

/// Reads a wire value strictly.
///
/// An unknown value is a [ServerFailure], not a default. Quietly relabelling
/// a voice entry as manual would put a wrong fact in front of someone with
/// nothing to show it was a guess; failing the read says plainly that the
/// app and the server disagree about the vocabulary.
TransactionSource _sourceFromJson(Object? raw) {
  for (final value in TransactionSource.values) {
    if (value.name == raw) return value;
  }
  throw ServerFailure(debugDetail: 'unknown transaction source: $raw');
}
