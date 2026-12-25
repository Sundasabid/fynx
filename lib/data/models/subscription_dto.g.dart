// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'subscription_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SubscriptionDto _$SubscriptionDtoFromJson(Map<String, dynamic> json) =>
    _SubscriptionDto(
      id: json['id'] as String,
      name: json['name'] as String,
      amountMinor: (json['amountMinor'] as num).toInt(),
      nextDueDate: DateTime.parse(json['nextDueDate'] as String),
      cycle: _cycleFromJson(json['cycle']),
      category: json['category'] as String,
    );

Map<String, dynamic> _$SubscriptionDtoToJson(_SubscriptionDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'amountMinor': instance.amountMinor,
      'nextDueDate': instance.nextDueDate.toIso8601String(),
      'cycle': _cycleToJson(instance.cycle),
      'category': instance.category,
    };
