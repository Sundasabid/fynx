import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/forwarded_sms.dart';

part 'forwarded_sms_dto.freezed.dart';
part 'forwarded_sms_dto.g.dart';

/// A bank SMS the user forwarded, as the API sends and receives it.
///
/// [rawText] is the person's own bank message. It must never be logged,
/// never appear in an error, and never go anywhere beyond the AI call it
/// exists for (audit L9). Nothing here puts it in a `toString`, and
/// `DioErrorMapper` never logs a request body.
@freezed
abstract class ForwardedSmsDto with _$ForwardedSmsDto {
  const factory ForwardedSmsDto({
    required String id,
    required String rawText,
    @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)
    required ForwardedSmsStatus status,
    String? merchantName,

    /// Paise. Null when the parse found no amount, which is different from
    /// an amount of zero.
    int? amountMinor,
    String? category,
    bool? isIncome,

    /// UTC: when the message arrived.
    required DateTime dateTime,

    /// The transaction this message became, once one was created from it.
    String? transactionId,
  }) = _ForwardedSmsDto;

  const ForwardedSmsDto._();

  factory ForwardedSmsDto.fromJson(Map<String, dynamic> json) =>
      _$ForwardedSmsDtoFromJson(json);

  ForwardedSmsEntity toEntity() => ForwardedSmsEntity(
    id: id,
    rawText: rawText,
    status: status,
    merchantName: merchantName,
    amountMinor: amountMinor,
    category: category,
    isIncome: isIncome,
    dateTime: dateTime.toUtc(),
    transactionId: transactionId,
  );

  factory ForwardedSmsDto.fromEntity(ForwardedSmsEntity entity) =>
      ForwardedSmsDto(
        id: entity.id,
        rawText: entity.rawText,
        status: entity.status,
        merchantName: entity.merchantName,
        amountMinor: entity.amountMinor,
        category: entity.category,
        isIncome: entity.isIncome,
        dateTime: entity.dateTime.toUtc(),
        transactionId: entity.transactionId,
      );
}

/// `parsed` / `notTransaction` / `failed` (BACKEND_CONTRACT.md §1.6).
String _statusToJson(ForwardedSmsStatus status) => status.name;

/// Strict. `notTransaction` and `failed` look the same on the list but mean
/// different things: one is a promotional text, the other is a message the
/// parser could not read and that is worth retrying.
ForwardedSmsStatus _statusFromJson(Object? raw) {
  for (final value in ForwardedSmsStatus.values) {
    if (value.name == raw) return value;
  }
  throw ServerFailure(debugDetail: 'unknown forwarded SMS status: $raw');
}
