// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'planned_purchase_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PlannedPurchaseDto _$PlannedPurchaseDtoFromJson(Map<String, dynamic> json) =>
    _PlannedPurchaseDto(
      id: json['id'] as String,
      name: json['name'] as String,
      amountMinor: (json['amountMinor'] as num).toInt(),
      targetDate: DateTime.parse(json['targetDate'] as String),
      createdAt: DateTime.parse(json['createdAt'] as String),
      aiAdvice: json['aiAdvice'] as String?,
    );

Map<String, dynamic> _$PlannedPurchaseDtoToJson(_PlannedPurchaseDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'amountMinor': instance.amountMinor,
      'targetDate': instance.targetDate.toIso8601String(),
      'createdAt': instance.createdAt.toIso8601String(),
      'aiAdvice': instance.aiAdvice,
    };
