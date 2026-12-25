// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'planned_purchase_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PlannedPurchaseDto {

 String get id; String get name;/// What it costs, in paise.
 int get amountMinor; DateTime get targetDate; DateTime get createdAt;/// What the co-pilot said about affording it. Stored so the screen does
/// not pay for the same answer twice.
 String? get aiAdvice;
/// Create a copy of PlannedPurchaseDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PlannedPurchaseDtoCopyWith<PlannedPurchaseDto> get copyWith => _$PlannedPurchaseDtoCopyWithImpl<PlannedPurchaseDto>(this as PlannedPurchaseDto, _$identity);

  /// Serializes this PlannedPurchaseDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PlannedPurchaseDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.targetDate, targetDate) || other.targetDate == targetDate)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.aiAdvice, aiAdvice) || other.aiAdvice == aiAdvice));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,amountMinor,targetDate,createdAt,aiAdvice);

@override
String toString() {
  return 'PlannedPurchaseDto(id: $id, name: $name, amountMinor: $amountMinor, targetDate: $targetDate, createdAt: $createdAt, aiAdvice: $aiAdvice)';
}


}

/// @nodoc
abstract mixin class $PlannedPurchaseDtoCopyWith<$Res>  {
  factory $PlannedPurchaseDtoCopyWith(PlannedPurchaseDto value, $Res Function(PlannedPurchaseDto) _then) = _$PlannedPurchaseDtoCopyWithImpl;
@useResult
$Res call({
 String id, String name, int amountMinor, DateTime targetDate, DateTime createdAt, String? aiAdvice
});




}
/// @nodoc
class _$PlannedPurchaseDtoCopyWithImpl<$Res>
    implements $PlannedPurchaseDtoCopyWith<$Res> {
  _$PlannedPurchaseDtoCopyWithImpl(this._self, this._then);

  final PlannedPurchaseDto _self;
  final $Res Function(PlannedPurchaseDto) _then;

/// Create a copy of PlannedPurchaseDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? amountMinor = null,Object? targetDate = null,Object? createdAt = null,Object? aiAdvice = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,targetDate: null == targetDate ? _self.targetDate : targetDate // ignore: cast_nullable_to_non_nullable
as DateTime,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,aiAdvice: freezed == aiAdvice ? _self.aiAdvice : aiAdvice // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [PlannedPurchaseDto].
extension PlannedPurchaseDtoPatterns on PlannedPurchaseDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PlannedPurchaseDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PlannedPurchaseDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PlannedPurchaseDto value)  $default,){
final _that = this;
switch (_that) {
case _PlannedPurchaseDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PlannedPurchaseDto value)?  $default,){
final _that = this;
switch (_that) {
case _PlannedPurchaseDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  int amountMinor,  DateTime targetDate,  DateTime createdAt,  String? aiAdvice)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PlannedPurchaseDto() when $default != null:
return $default(_that.id,_that.name,_that.amountMinor,_that.targetDate,_that.createdAt,_that.aiAdvice);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  int amountMinor,  DateTime targetDate,  DateTime createdAt,  String? aiAdvice)  $default,) {final _that = this;
switch (_that) {
case _PlannedPurchaseDto():
return $default(_that.id,_that.name,_that.amountMinor,_that.targetDate,_that.createdAt,_that.aiAdvice);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  int amountMinor,  DateTime targetDate,  DateTime createdAt,  String? aiAdvice)?  $default,) {final _that = this;
switch (_that) {
case _PlannedPurchaseDto() when $default != null:
return $default(_that.id,_that.name,_that.amountMinor,_that.targetDate,_that.createdAt,_that.aiAdvice);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PlannedPurchaseDto extends PlannedPurchaseDto {
  const _PlannedPurchaseDto({required this.id, required this.name, required this.amountMinor, required this.targetDate, required this.createdAt, this.aiAdvice}): super._();
  factory _PlannedPurchaseDto.fromJson(Map<String, dynamic> json) => _$PlannedPurchaseDtoFromJson(json);

@override final  String id;
@override final  String name;
/// What it costs, in paise.
@override final  int amountMinor;
@override final  DateTime targetDate;
@override final  DateTime createdAt;
/// What the co-pilot said about affording it. Stored so the screen does
/// not pay for the same answer twice.
@override final  String? aiAdvice;

/// Create a copy of PlannedPurchaseDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PlannedPurchaseDtoCopyWith<_PlannedPurchaseDto> get copyWith => __$PlannedPurchaseDtoCopyWithImpl<_PlannedPurchaseDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PlannedPurchaseDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PlannedPurchaseDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.targetDate, targetDate) || other.targetDate == targetDate)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.aiAdvice, aiAdvice) || other.aiAdvice == aiAdvice));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,amountMinor,targetDate,createdAt,aiAdvice);

@override
String toString() {
  return 'PlannedPurchaseDto(id: $id, name: $name, amountMinor: $amountMinor, targetDate: $targetDate, createdAt: $createdAt, aiAdvice: $aiAdvice)';
}


}

/// @nodoc
abstract mixin class _$PlannedPurchaseDtoCopyWith<$Res> implements $PlannedPurchaseDtoCopyWith<$Res> {
  factory _$PlannedPurchaseDtoCopyWith(_PlannedPurchaseDto value, $Res Function(_PlannedPurchaseDto) _then) = __$PlannedPurchaseDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, int amountMinor, DateTime targetDate, DateTime createdAt, String? aiAdvice
});




}
/// @nodoc
class __$PlannedPurchaseDtoCopyWithImpl<$Res>
    implements _$PlannedPurchaseDtoCopyWith<$Res> {
  __$PlannedPurchaseDtoCopyWithImpl(this._self, this._then);

  final _PlannedPurchaseDto _self;
  final $Res Function(_PlannedPurchaseDto) _then;

/// Create a copy of PlannedPurchaseDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? amountMinor = null,Object? targetDate = null,Object? createdAt = null,Object? aiAdvice = freezed,}) {
  return _then(_PlannedPurchaseDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,targetDate: null == targetDate ? _self.targetDate : targetDate // ignore: cast_nullable_to_non_nullable
as DateTime,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,aiAdvice: freezed == aiAdvice ? _self.aiAdvice : aiAdvice // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
