// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'category_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_CategoryDto _$CategoryDtoFromJson(Map<String, dynamic> json) => _CategoryDto(
  id: json['id'] as String,
  name: json['name'] as String,
  iconCodePoint: json['iconCodePoint'] as String,
  colorHex: json['colorHex'] as String,
  type: _typeFromJson(json['type']),
  isDefault: json['isDefault'] as bool? ?? false,
);

Map<String, dynamic> _$CategoryDtoToJson(_CategoryDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'iconCodePoint': instance.iconCodePoint,
      'colorHex': instance.colorHex,
      'type': _typeToJson(instance.type),
      'isDefault': instance.isDefault,
    };
