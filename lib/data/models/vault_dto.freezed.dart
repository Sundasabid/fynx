// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'vault_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$VaultDto {

 String get id; String get name;/// Both in paise.
 int get targetAmountMinor; int get savedAmountMinor; String get colorHex; String get iconName;/// UTC. Used for the "newest first" order, so it is the server's sort
/// key as well as something the app shows.
 DateTime get createdAt;
/// Create a copy of VaultDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VaultDtoCopyWith<VaultDto> get copyWith => _$VaultDtoCopyWithImpl<VaultDto>(this as VaultDto, _$identity);

  /// Serializes this VaultDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is VaultDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.targetAmountMinor, targetAmountMinor) || other.targetAmountMinor == targetAmountMinor)&&(identical(other.savedAmountMinor, savedAmountMinor) || other.savedAmountMinor == savedAmountMinor)&&(identical(other.colorHex, colorHex) || other.colorHex == colorHex)&&(identical(other.iconName, iconName) || other.iconName == iconName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,targetAmountMinor,savedAmountMinor,colorHex,iconName,createdAt);

@override
String toString() {
  return 'VaultDto(id: $id, name: $name, targetAmountMinor: $targetAmountMinor, savedAmountMinor: $savedAmountMinor, colorHex: $colorHex, iconName: $iconName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $VaultDtoCopyWith<$Res>  {
  factory $VaultDtoCopyWith(VaultDto value, $Res Function(VaultDto) _then) = _$VaultDtoCopyWithImpl;
@useResult
$Res call({
 String id, String name, int targetAmountMinor, int savedAmountMinor, String colorHex, String iconName, DateTime createdAt
});




}
/// @nodoc
class _$VaultDtoCopyWithImpl<$Res>
    implements $VaultDtoCopyWith<$Res> {
  _$VaultDtoCopyWithImpl(this._self, this._then);

  final VaultDto _self;
  final $Res Function(VaultDto) _then;

/// Create a copy of VaultDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? targetAmountMinor = null,Object? savedAmountMinor = null,Object? colorHex = null,Object? iconName = null,Object? createdAt = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,targetAmountMinor: null == targetAmountMinor ? _self.targetAmountMinor : targetAmountMinor // ignore: cast_nullable_to_non_nullable
as int,savedAmountMinor: null == savedAmountMinor ? _self.savedAmountMinor : savedAmountMinor // ignore: cast_nullable_to_non_nullable
as int,colorHex: null == colorHex ? _self.colorHex : colorHex // ignore: cast_nullable_to_non_nullable
as String,iconName: null == iconName ? _self.iconName : iconName // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [VaultDto].
extension VaultDtoPatterns on VaultDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _VaultDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _VaultDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _VaultDto value)  $default,){
final _that = this;
switch (_that) {
case _VaultDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _VaultDto value)?  $default,){
final _that = this;
switch (_that) {
case _VaultDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  int targetAmountMinor,  int savedAmountMinor,  String colorHex,  String iconName,  DateTime createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _VaultDto() when $default != null:
return $default(_that.id,_that.name,_that.targetAmountMinor,_that.savedAmountMinor,_that.colorHex,_that.iconName,_that.createdAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  int targetAmountMinor,  int savedAmountMinor,  String colorHex,  String iconName,  DateTime createdAt)  $default,) {final _that = this;
switch (_that) {
case _VaultDto():
return $default(_that.id,_that.name,_that.targetAmountMinor,_that.savedAmountMinor,_that.colorHex,_that.iconName,_that.createdAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  int targetAmountMinor,  int savedAmountMinor,  String colorHex,  String iconName,  DateTime createdAt)?  $default,) {final _that = this;
switch (_that) {
case _VaultDto() when $default != null:
return $default(_that.id,_that.name,_that.targetAmountMinor,_that.savedAmountMinor,_that.colorHex,_that.iconName,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _VaultDto extends VaultDto {
  const _VaultDto({required this.id, required this.name, required this.targetAmountMinor, required this.savedAmountMinor, required this.colorHex, required this.iconName, required this.createdAt}): super._();
  factory _VaultDto.fromJson(Map<String, dynamic> json) => _$VaultDtoFromJson(json);

@override final  String id;
@override final  String name;
/// Both in paise.
@override final  int targetAmountMinor;
@override final  int savedAmountMinor;
@override final  String colorHex;
@override final  String iconName;
/// UTC. Used for the "newest first" order, so it is the server's sort
/// key as well as something the app shows.
@override final  DateTime createdAt;

/// Create a copy of VaultDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$VaultDtoCopyWith<_VaultDto> get copyWith => __$VaultDtoCopyWithImpl<_VaultDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$VaultDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _VaultDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.targetAmountMinor, targetAmountMinor) || other.targetAmountMinor == targetAmountMinor)&&(identical(other.savedAmountMinor, savedAmountMinor) || other.savedAmountMinor == savedAmountMinor)&&(identical(other.colorHex, colorHex) || other.colorHex == colorHex)&&(identical(other.iconName, iconName) || other.iconName == iconName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,targetAmountMinor,savedAmountMinor,colorHex,iconName,createdAt);

@override
String toString() {
  return 'VaultDto(id: $id, name: $name, targetAmountMinor: $targetAmountMinor, savedAmountMinor: $savedAmountMinor, colorHex: $colorHex, iconName: $iconName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$VaultDtoCopyWith<$Res> implements $VaultDtoCopyWith<$Res> {
  factory _$VaultDtoCopyWith(_VaultDto value, $Res Function(_VaultDto) _then) = __$VaultDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, int targetAmountMinor, int savedAmountMinor, String colorHex, String iconName, DateTime createdAt
});




}
/// @nodoc
class __$VaultDtoCopyWithImpl<$Res>
    implements _$VaultDtoCopyWith<$Res> {
  __$VaultDtoCopyWithImpl(this._self, this._then);

  final _VaultDto _self;
  final $Res Function(_VaultDto) _then;

/// Create a copy of VaultDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? targetAmountMinor = null,Object? savedAmountMinor = null,Object? colorHex = null,Object? iconName = null,Object? createdAt = null,}) {
  return _then(_VaultDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,targetAmountMinor: null == targetAmountMinor ? _self.targetAmountMinor : targetAmountMinor // ignore: cast_nullable_to_non_nullable
as int,savedAmountMinor: null == savedAmountMinor ? _self.savedAmountMinor : savedAmountMinor // ignore: cast_nullable_to_non_nullable
as int,colorHex: null == colorHex ? _self.colorHex : colorHex // ignore: cast_nullable_to_non_nullable
as String,iconName: null == iconName ? _self.iconName : iconName // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
