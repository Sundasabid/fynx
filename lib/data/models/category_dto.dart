import 'package:freezed_annotation/freezed_annotation.dart';

import '../../core/error/failures.dart';
import '../../domain/entities/category.dart';

part 'category_dto.freezed.dart';
part 'category_dto.g.dart';

/// A spend category as the API sends and receives it.
@freezed
abstract class CategoryDto with _$CategoryDto {
  const factory CategoryDto({
    required String id,
    required String name,

    /// A Material icon's code point, as a hex string (`0xe586`). Kept as a
    /// string because that is what the entity and the database already hold;
    /// the icon is resolved at the widget, not here.
    required String iconCodePoint,

    /// `0xAARRGGBB`, as a hex string.
    required String colorHex,
    @JsonKey(fromJson: _typeFromJson, toJson: _typeToJson)
    required CategoryType type,

    /// One of the defaults every account is seeded with. The app shows these
    /// differently and will not let them be deleted.
    @Default(false) bool isDefault,
  }) = _CategoryDto;

  const CategoryDto._();

  factory CategoryDto.fromJson(Map<String, dynamic> json) =>
      _$CategoryDtoFromJson(json);

  CategoryEntity toEntity() => CategoryEntity(
    id: id,
    name: name,
    iconCodePoint: iconCodePoint,
    colorHex: colorHex,
    type: type,
    isDefault: isDefault,
  );

  factory CategoryDto.fromEntity(CategoryEntity entity) => CategoryDto(
    id: entity.id,
    name: entity.name,
    iconCodePoint: entity.iconCodePoint,
    colorHex: entity.colorHex,
    type: entity.type,
    isDefault: entity.isDefault,
  );
}

/// `expense` / `income` — the enum's own name (BACKEND_CONTRACT.md §1.6).
String _typeToJson(CategoryType type) => type.name;

/// Strict, like every other wire enum: filing an income category under
/// expenses would quietly wreck every total on the dashboard.
CategoryType _typeFromJson(Object? raw) {
  for (final value in CategoryType.values) {
    if (value.name == raw) return value;
  }
  throw ServerFailure(debugDetail: 'unknown category type: $raw');
}
