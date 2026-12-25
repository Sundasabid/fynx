// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vault_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_VaultDto _$VaultDtoFromJson(Map<String, dynamic> json) => _VaultDto(
  id: json['id'] as String,
  name: json['name'] as String,
  targetAmountMinor: (json['targetAmountMinor'] as num).toInt(),
  savedAmountMinor: (json['savedAmountMinor'] as num).toInt(),
  colorHex: json['colorHex'] as String,
  iconName: json['iconName'] as String,
  createdAt: DateTime.parse(json['createdAt'] as String),
);

Map<String, dynamic> _$VaultDtoToJson(_VaultDto instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'targetAmountMinor': instance.targetAmountMinor,
  'savedAmountMinor': instance.savedAmountMinor,
  'colorHex': instance.colorHex,
  'iconName': instance.iconName,
  'createdAt': instance.createdAt.toIso8601String(),
};
