// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'budget_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$BudgetDto {

 String get id; String get category;/// The ceiling for the period, in paise.
 int get limitMinor;/// Spent against it so far, in paise. The server owns this figure: it
/// moves with every transaction, inside the same database transaction
/// that writes the row (audit C5).
 int get spentMinor; String get period;
/// Create a copy of BudgetDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BudgetDtoCopyWith<BudgetDto> get copyWith => _$BudgetDtoCopyWithImpl<BudgetDto>(this as BudgetDto, _$identity);

  /// Serializes this BudgetDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BudgetDto&&(identical(other.id, id) || other.id == id)&&(identical(other.category, category) || other.category == category)&&(identical(other.limitMinor, limitMinor) || other.limitMinor == limitMinor)&&(identical(other.spentMinor, spentMinor) || other.spentMinor == spentMinor)&&(identical(other.period, period) || other.period == period));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,category,limitMinor,spentMinor,period);

@override
String toString() {
  return 'BudgetDto(id: $id, category: $category, limitMinor: $limitMinor, spentMinor: $spentMinor, period: $period)';
}


}

/// @nodoc
abstract mixin class $BudgetDtoCopyWith<$Res>  {
  factory $BudgetDtoCopyWith(BudgetDto value, $Res Function(BudgetDto) _then) = _$BudgetDtoCopyWithImpl;
@useResult
$Res call({
 String id, String category, int limitMinor, int spentMinor, String period
});




}
/// @nodoc
class _$BudgetDtoCopyWithImpl<$Res>
    implements $BudgetDtoCopyWith<$Res> {
  _$BudgetDtoCopyWithImpl(this._self, this._then);

  final BudgetDto _self;
  final $Res Function(BudgetDto) _then;

/// Create a copy of BudgetDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? category = null,Object? limitMinor = null,Object? spentMinor = null,Object? period = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,limitMinor: null == limitMinor ? _self.limitMinor : limitMinor // ignore: cast_nullable_to_non_nullable
as int,spentMinor: null == spentMinor ? _self.spentMinor : spentMinor // ignore: cast_nullable_to_non_nullable
as int,period: null == period ? _self.period : period // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BudgetDto].
extension BudgetDtoPatterns on BudgetDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BudgetDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BudgetDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BudgetDto value)  $default,){
final _that = this;
switch (_that) {
case _BudgetDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BudgetDto value)?  $default,){
final _that = this;
switch (_that) {
case _BudgetDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String category,  int limitMinor,  int spentMinor,  String period)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BudgetDto() when $default != null:
return $default(_that.id,_that.category,_that.limitMinor,_that.spentMinor,_that.period);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String category,  int limitMinor,  int spentMinor,  String period)  $default,) {final _that = this;
switch (_that) {
case _BudgetDto():
return $default(_that.id,_that.category,_that.limitMinor,_that.spentMinor,_that.period);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String category,  int limitMinor,  int spentMinor,  String period)?  $default,) {final _that = this;
switch (_that) {
case _BudgetDto() when $default != null:
return $default(_that.id,_that.category,_that.limitMinor,_that.spentMinor,_that.period);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BudgetDto extends BudgetDto {
  const _BudgetDto({required this.id, required this.category, required this.limitMinor, required this.spentMinor, this.period = 'Monthly'}): super._();
  factory _BudgetDto.fromJson(Map<String, dynamic> json) => _$BudgetDtoFromJson(json);

@override final  String id;
@override final  String category;
/// The ceiling for the period, in paise.
@override final  int limitMinor;
/// Spent against it so far, in paise. The server owns this figure: it
/// moves with every transaction, inside the same database transaction
/// that writes the row (audit C5).
@override final  int spentMinor;
@override@JsonKey() final  String period;

/// Create a copy of BudgetDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BudgetDtoCopyWith<_BudgetDto> get copyWith => __$BudgetDtoCopyWithImpl<_BudgetDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BudgetDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BudgetDto&&(identical(other.id, id) || other.id == id)&&(identical(other.category, category) || other.category == category)&&(identical(other.limitMinor, limitMinor) || other.limitMinor == limitMinor)&&(identical(other.spentMinor, spentMinor) || other.spentMinor == spentMinor)&&(identical(other.period, period) || other.period == period));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,category,limitMinor,spentMinor,period);

@override
String toString() {
  return 'BudgetDto(id: $id, category: $category, limitMinor: $limitMinor, spentMinor: $spentMinor, period: $period)';
}


}

/// @nodoc
abstract mixin class _$BudgetDtoCopyWith<$Res> implements $BudgetDtoCopyWith<$Res> {
  factory _$BudgetDtoCopyWith(_BudgetDto value, $Res Function(_BudgetDto) _then) = __$BudgetDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String category, int limitMinor, int spentMinor, String period
});




}
/// @nodoc
class __$BudgetDtoCopyWithImpl<$Res>
    implements _$BudgetDtoCopyWith<$Res> {
  __$BudgetDtoCopyWithImpl(this._self, this._then);

  final _BudgetDto _self;
  final $Res Function(_BudgetDto) _then;

/// Create a copy of BudgetDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? category = null,Object? limitMinor = null,Object? spentMinor = null,Object? period = null,}) {
  return _then(_BudgetDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,limitMinor: null == limitMinor ? _self.limitMinor : limitMinor // ignore: cast_nullable_to_non_nullable
as int,spentMinor: null == spentMinor ? _self.spentMinor : spentMinor // ignore: cast_nullable_to_non_nullable
as int,period: null == period ? _self.period : period // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
