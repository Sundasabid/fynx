// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'credit_score_snapshot_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CreditScoreSnapshotDto {

/// `yyyy-MM`. The upsert key, so recalculating a month replaces its
/// snapshot instead of adding another.
 String get monthKey; int get overallScore; DateTime get savedAt;
/// Create a copy of CreditScoreSnapshotDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CreditScoreSnapshotDtoCopyWith<CreditScoreSnapshotDto> get copyWith => _$CreditScoreSnapshotDtoCopyWithImpl<CreditScoreSnapshotDto>(this as CreditScoreSnapshotDto, _$identity);

  /// Serializes this CreditScoreSnapshotDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CreditScoreSnapshotDto&&(identical(other.monthKey, monthKey) || other.monthKey == monthKey)&&(identical(other.overallScore, overallScore) || other.overallScore == overallScore)&&(identical(other.savedAt, savedAt) || other.savedAt == savedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,monthKey,overallScore,savedAt);

@override
String toString() {
  return 'CreditScoreSnapshotDto(monthKey: $monthKey, overallScore: $overallScore, savedAt: $savedAt)';
}


}

/// @nodoc
abstract mixin class $CreditScoreSnapshotDtoCopyWith<$Res>  {
  factory $CreditScoreSnapshotDtoCopyWith(CreditScoreSnapshotDto value, $Res Function(CreditScoreSnapshotDto) _then) = _$CreditScoreSnapshotDtoCopyWithImpl;
@useResult
$Res call({
 String monthKey, int overallScore, DateTime savedAt
});




}
/// @nodoc
class _$CreditScoreSnapshotDtoCopyWithImpl<$Res>
    implements $CreditScoreSnapshotDtoCopyWith<$Res> {
  _$CreditScoreSnapshotDtoCopyWithImpl(this._self, this._then);

  final CreditScoreSnapshotDto _self;
  final $Res Function(CreditScoreSnapshotDto) _then;

/// Create a copy of CreditScoreSnapshotDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? monthKey = null,Object? overallScore = null,Object? savedAt = null,}) {
  return _then(_self.copyWith(
monthKey: null == monthKey ? _self.monthKey : monthKey // ignore: cast_nullable_to_non_nullable
as String,overallScore: null == overallScore ? _self.overallScore : overallScore // ignore: cast_nullable_to_non_nullable
as int,savedAt: null == savedAt ? _self.savedAt : savedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [CreditScoreSnapshotDto].
extension CreditScoreSnapshotDtoPatterns on CreditScoreSnapshotDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CreditScoreSnapshotDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CreditScoreSnapshotDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CreditScoreSnapshotDto value)  $default,){
final _that = this;
switch (_that) {
case _CreditScoreSnapshotDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CreditScoreSnapshotDto value)?  $default,){
final _that = this;
switch (_that) {
case _CreditScoreSnapshotDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String monthKey,  int overallScore,  DateTime savedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CreditScoreSnapshotDto() when $default != null:
return $default(_that.monthKey,_that.overallScore,_that.savedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String monthKey,  int overallScore,  DateTime savedAt)  $default,) {final _that = this;
switch (_that) {
case _CreditScoreSnapshotDto():
return $default(_that.monthKey,_that.overallScore,_that.savedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String monthKey,  int overallScore,  DateTime savedAt)?  $default,) {final _that = this;
switch (_that) {
case _CreditScoreSnapshotDto() when $default != null:
return $default(_that.monthKey,_that.overallScore,_that.savedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CreditScoreSnapshotDto extends CreditScoreSnapshotDto {
  const _CreditScoreSnapshotDto({required this.monthKey, required this.overallScore, required this.savedAt}): super._();
  factory _CreditScoreSnapshotDto.fromJson(Map<String, dynamic> json) => _$CreditScoreSnapshotDtoFromJson(json);

/// `yyyy-MM`. The upsert key, so recalculating a month replaces its
/// snapshot instead of adding another.
@override final  String monthKey;
@override final  int overallScore;
@override final  DateTime savedAt;

/// Create a copy of CreditScoreSnapshotDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CreditScoreSnapshotDtoCopyWith<_CreditScoreSnapshotDto> get copyWith => __$CreditScoreSnapshotDtoCopyWithImpl<_CreditScoreSnapshotDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CreditScoreSnapshotDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CreditScoreSnapshotDto&&(identical(other.monthKey, monthKey) || other.monthKey == monthKey)&&(identical(other.overallScore, overallScore) || other.overallScore == overallScore)&&(identical(other.savedAt, savedAt) || other.savedAt == savedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,monthKey,overallScore,savedAt);

@override
String toString() {
  return 'CreditScoreSnapshotDto(monthKey: $monthKey, overallScore: $overallScore, savedAt: $savedAt)';
}


}

/// @nodoc
abstract mixin class _$CreditScoreSnapshotDtoCopyWith<$Res> implements $CreditScoreSnapshotDtoCopyWith<$Res> {
  factory _$CreditScoreSnapshotDtoCopyWith(_CreditScoreSnapshotDto value, $Res Function(_CreditScoreSnapshotDto) _then) = __$CreditScoreSnapshotDtoCopyWithImpl;
@override @useResult
$Res call({
 String monthKey, int overallScore, DateTime savedAt
});




}
/// @nodoc
class __$CreditScoreSnapshotDtoCopyWithImpl<$Res>
    implements _$CreditScoreSnapshotDtoCopyWith<$Res> {
  __$CreditScoreSnapshotDtoCopyWithImpl(this._self, this._then);

  final _CreditScoreSnapshotDto _self;
  final $Res Function(_CreditScoreSnapshotDto) _then;

/// Create a copy of CreditScoreSnapshotDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? monthKey = null,Object? overallScore = null,Object? savedAt = null,}) {
  return _then(_CreditScoreSnapshotDto(
monthKey: null == monthKey ? _self.monthKey : monthKey // ignore: cast_nullable_to_non_nullable
as String,overallScore: null == overallScore ? _self.overallScore : overallScore // ignore: cast_nullable_to_non_nullable
as int,savedAt: null == savedAt ? _self.savedAt : savedAt // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
