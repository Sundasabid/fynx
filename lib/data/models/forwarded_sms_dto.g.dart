// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'forwarded_sms_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ForwardedSmsDto _$ForwardedSmsDtoFromJson(Map<String, dynamic> json) =>
    _ForwardedSmsDto(
      id: json['id'] as String,
      rawText: json['rawText'] as String,
      status: _statusFromJson(json['status']),
      merchantName: json['merchantName'] as String?,
      amountMinor: (json['amountMinor'] as num?)?.toInt(),
      category: json['category'] as String?,
      isIncome: json['isIncome'] as bool?,
      dateTime: DateTime.parse(json['dateTime'] as String),
      transactionId: json['transactionId'] as String?,
    );

Map<String, dynamic> _$ForwardedSmsDtoToJson(_ForwardedSmsDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'rawText': instance.rawText,
      'status': _statusToJson(instance.status),
      'merchantName': instance.merchantName,
      'amountMinor': instance.amountMinor,
      'category': instance.category,
      'isIncome': instance.isIncome,
      'dateTime': instance.dateTime.toIso8601String(),
      'transactionId': instance.transactionId,
    };
