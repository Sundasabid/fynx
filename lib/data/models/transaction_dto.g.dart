// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transaction_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_TransactionDto _$TransactionDtoFromJson(Map<String, dynamic> json) =>
    _TransactionDto(
      id: json['id'] as String,
      merchant: json['merchant'] as String,
      category: json['category'] as String,
      amountMinor: (json['amountMinor'] as num).toInt(),
      dateTime: DateTime.parse(json['dateTime'] as String),
      paymentMethod: json['paymentMethod'] as String,
      source: _sourceFromJson(json['source']),
      isIncome: json['isIncome'] as bool,
      receiptId: json['receiptId'] as String?,
      smsRecordId: json['smsRecordId'] as String?,
      voiceRecordId: json['voiceRecordId'] as String?,
    );

Map<String, dynamic> _$TransactionDtoToJson(_TransactionDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'merchant': instance.merchant,
      'category': instance.category,
      'amountMinor': instance.amountMinor,
      'dateTime': instance.dateTime.toIso8601String(),
      'paymentMethod': instance.paymentMethod,
      'source': _sourceToJson(instance.source),
      'isIncome': instance.isIncome,
      'receiptId': instance.receiptId,
      'smsRecordId': instance.smsRecordId,
      'voiceRecordId': instance.voiceRecordId,
    };
