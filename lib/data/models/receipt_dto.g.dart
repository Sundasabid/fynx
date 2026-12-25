// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'receipt_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_ReceiptDto _$ReceiptDtoFromJson(Map<String, dynamic> json) => _ReceiptDto(
  id: json['id'] as String,
  imagePath: json['imagePath'] as String,
  merchantName: json['merchantName'] as String,
  amountMinor: (json['amountMinor'] as num).toInt(),
  category: json['category'] as String,
  dateTime: DateTime.parse(json['dateTime'] as String),
);

Map<String, dynamic> _$ReceiptDtoToJson(_ReceiptDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'imagePath': instance.imagePath,
      'merchantName': instance.merchantName,
      'amountMinor': instance.amountMinor,
      'category': instance.category,
      'dateTime': instance.dateTime.toIso8601String(),
    };
