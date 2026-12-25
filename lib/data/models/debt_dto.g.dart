// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'debt_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_DebtDto _$DebtDtoFromJson(Map<String, dynamic> json) => _DebtDto(
  id: json['id'] as String,
  personName: json['personName'] as String,
  phoneNumber: json['phoneNumber'] as String?,
  amountMinor: (json['amountMinor'] as num).toInt(),
  dateTime: DateTime.parse(json['dateTime'] as String),
  type: _typeFromJson(json['type']),
  isSettled: json['isSettled'] as bool? ?? false,
);

Map<String, dynamic> _$DebtDtoToJson(_DebtDto instance) => <String, dynamic>{
  'id': instance.id,
  'personName': instance.personName,
  'phoneNumber': instance.phoneNumber,
  'amountMinor': instance.amountMinor,
  'dateTime': instance.dateTime.toIso8601String(),
  'type': _typeToJson(instance.type),
  'isSettled': instance.isSettled,
};
