import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/debt.dart';

part 'debt_dto.freezed.dart';
part 'debt_dto.g.dart';

/// Money lent to or borrowed from someone, as the API sends it.
@freezed
abstract class DebtDto with _$DebtDto {
  const factory DebtDto({
    required String id,
    required String personName,
    String? phoneNumber,

    /// What is owed, in paise.
    required int amountMinor,

    /// UTC: when it was lent or borrowed.
    required DateTime dateTime,
    @JsonKey(fromJson: _typeFromJson, toJson: _typeToJson)
    required DebtType type,
    @Default(false) bool isSettled,
  }) = _DebtDto;

  const DebtDto._();

  factory DebtDto.fromJson(Map<String, dynamic> json) =>
      _$DebtDtoFromJson(json);

  DebtEntity toEntity() => DebtEntity(
    id: id,
    personName: personName,
    phoneNumber: phoneNumber,
    amountMinor: amountMinor,
    dateTime: dateTime.toUtc(),
    type: type,
    isSettled: isSettled,
  );

  factory DebtDto.fromEntity(DebtEntity entity) => DebtDto(
    id: entity.id,
    personName: entity.personName,
    phoneNumber: entity.phoneNumber,
    amountMinor: entity.amountMinor,
    dateTime: entity.dateTime.toUtc(),
    type: entity.type,
    isSettled: entity.isSettled,
  );
}

/// `lended` / `borrowed` (BACKEND_CONTRACT.md §1.6).
String _typeToJson(DebtType type) => type.name;

/// Strict. Reading "lent" as "borrowed" reverses who owes whom, which is the
/// single fact the whole screen exists to record.
DebtType _typeFromJson(Object? raw) {
  for (final value in DebtType.values) {
    if (value.name == raw) return value;
  }
  throw ServerFailure(debugDetail: 'unknown debt type: $raw');
}
