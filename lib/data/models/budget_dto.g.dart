// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'budget_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_BudgetDto _$BudgetDtoFromJson(Map<String, dynamic> json) => _BudgetDto(
  id: json['id'] as String,
  category: json['category'] as String,
  limitMinor: (json['limitMinor'] as num).toInt(),
  spentMinor: (json['spentMinor'] as num).toInt(),
  period: json['period'] as String? ?? 'Monthly',
);

Map<String, dynamic> _$BudgetDtoToJson(_BudgetDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'category': instance.category,
      'limitMinor': instance.limitMinor,
      'spentMinor': instance.spentMinor,
      'period': instance.period,
    };
