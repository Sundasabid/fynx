// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'penny_challenge_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PennyChallengeDto {

 String get id; String get title; String get description;/// The Monday the challenge belongs to, UTC.
 DateTime get weekStart; bool get isAccepted; bool get isCompleted; DateTime? get completedAt;/// What completing it saved, in paise.
 int? get savingsAmountMinor;
/// Create a copy of PennyChallengeDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PennyChallengeDtoCopyWith<PennyChallengeDto> get copyWith => _$PennyChallengeDtoCopyWithImpl<PennyChallengeDto>(this as PennyChallengeDto, _$identity);

  /// Serializes this PennyChallengeDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PennyChallengeDto&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.weekStart, weekStart) || other.weekStart == weekStart)&&(identical(other.isAccepted, isAccepted) || other.isAccepted == isAccepted)&&(identical(other.isCompleted, isCompleted) || other.isCompleted == isCompleted)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.savingsAmountMinor, savingsAmountMinor) || other.savingsAmountMinor == savingsAmountMinor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,title,description,weekStart,isAccepted,isCompleted,completedAt,savingsAmountMinor);

@override
String toString() {
  return 'PennyChallengeDto(id: $id, title: $title, description: $description, weekStart: $weekStart, isAccepted: $isAccepted, isCompleted: $isCompleted, completedAt: $completedAt, savingsAmountMinor: $savingsAmountMinor)';
}


}

/// @nodoc
abstract mixin class $PennyChallengeDtoCopyWith<$Res>  {
  factory $PennyChallengeDtoCopyWith(PennyChallengeDto value, $Res Function(PennyChallengeDto) _then) = _$PennyChallengeDtoCopyWithImpl;
@useResult
$Res call({
 String id, String title, String description, DateTime weekStart, bool isAccepted, bool isCompleted, DateTime? completedAt, int? savingsAmountMinor
});




}
/// @nodoc
class _$PennyChallengeDtoCopyWithImpl<$Res>
    implements $PennyChallengeDtoCopyWith<$Res> {
  _$PennyChallengeDtoCopyWithImpl(this._self, this._then);

  final PennyChallengeDto _self;
  final $Res Function(PennyChallengeDto) _then;

/// Create a copy of PennyChallengeDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? description = null,Object? weekStart = null,Object? isAccepted = null,Object? isCompleted = null,Object? completedAt = freezed,Object? savingsAmountMinor = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,weekStart: null == weekStart ? _self.weekStart : weekStart // ignore: cast_nullable_to_non_nullable
as DateTime,isAccepted: null == isAccepted ? _self.isAccepted : isAccepted // ignore: cast_nullable_to_non_nullable
as bool,isCompleted: null == isCompleted ? _self.isCompleted : isCompleted // ignore: cast_nullable_to_non_nullable
as bool,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,savingsAmountMinor: freezed == savingsAmountMinor ? _self.savingsAmountMinor : savingsAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [PennyChallengeDto].
extension PennyChallengeDtoPatterns on PennyChallengeDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PennyChallengeDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PennyChallengeDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PennyChallengeDto value)  $default,){
final _that = this;
switch (_that) {
case _PennyChallengeDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PennyChallengeDto value)?  $default,){
final _that = this;
switch (_that) {
case _PennyChallengeDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  String description,  DateTime weekStart,  bool isAccepted,  bool isCompleted,  DateTime? completedAt,  int? savingsAmountMinor)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PennyChallengeDto() when $default != null:
return $default(_that.id,_that.title,_that.description,_that.weekStart,_that.isAccepted,_that.isCompleted,_that.completedAt,_that.savingsAmountMinor);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  String description,  DateTime weekStart,  bool isAccepted,  bool isCompleted,  DateTime? completedAt,  int? savingsAmountMinor)  $default,) {final _that = this;
switch (_that) {
case _PennyChallengeDto():
return $default(_that.id,_that.title,_that.description,_that.weekStart,_that.isAccepted,_that.isCompleted,_that.completedAt,_that.savingsAmountMinor);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  String description,  DateTime weekStart,  bool isAccepted,  bool isCompleted,  DateTime? completedAt,  int? savingsAmountMinor)?  $default,) {final _that = this;
switch (_that) {
case _PennyChallengeDto() when $default != null:
return $default(_that.id,_that.title,_that.description,_that.weekStart,_that.isAccepted,_that.isCompleted,_that.completedAt,_that.savingsAmountMinor);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PennyChallengeDto extends PennyChallengeDto {
  const _PennyChallengeDto({required this.id, required this.title, required this.description, required this.weekStart, this.isAccepted = false, this.isCompleted = false, this.completedAt, this.savingsAmountMinor}): super._();
  factory _PennyChallengeDto.fromJson(Map<String, dynamic> json) => _$PennyChallengeDtoFromJson(json);

@override final  String id;
@override final  String title;
@override final  String description;
/// The Monday the challenge belongs to, UTC.
@override final  DateTime weekStart;
@override@JsonKey() final  bool isAccepted;
@override@JsonKey() final  bool isCompleted;
@override final  DateTime? completedAt;
/// What completing it saved, in paise.
@override final  int? savingsAmountMinor;

/// Create a copy of PennyChallengeDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PennyChallengeDtoCopyWith<_PennyChallengeDto> get copyWith => __$PennyChallengeDtoCopyWithImpl<_PennyChallengeDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PennyChallengeDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PennyChallengeDto&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.weekStart, weekStart) || other.weekStart == weekStart)&&(identical(other.isAccepted, isAccepted) || other.isAccepted == isAccepted)&&(identical(other.isCompleted, isCompleted) || other.isCompleted == isCompleted)&&(identical(other.completedAt, completedAt) || other.completedAt == completedAt)&&(identical(other.savingsAmountMinor, savingsAmountMinor) || other.savingsAmountMinor == savingsAmountMinor));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,title,description,weekStart,isAccepted,isCompleted,completedAt,savingsAmountMinor);

@override
String toString() {
  return 'PennyChallengeDto(id: $id, title: $title, description: $description, weekStart: $weekStart, isAccepted: $isAccepted, isCompleted: $isCompleted, completedAt: $completedAt, savingsAmountMinor: $savingsAmountMinor)';
}


}

/// @nodoc
abstract mixin class _$PennyChallengeDtoCopyWith<$Res> implements $PennyChallengeDtoCopyWith<$Res> {
  factory _$PennyChallengeDtoCopyWith(_PennyChallengeDto value, $Res Function(_PennyChallengeDto) _then) = __$PennyChallengeDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, String description, DateTime weekStart, bool isAccepted, bool isCompleted, DateTime? completedAt, int? savingsAmountMinor
});




}
/// @nodoc
class __$PennyChallengeDtoCopyWithImpl<$Res>
    implements _$PennyChallengeDtoCopyWith<$Res> {
  __$PennyChallengeDtoCopyWithImpl(this._self, this._then);

  final _PennyChallengeDto _self;
  final $Res Function(_PennyChallengeDto) _then;

/// Create a copy of PennyChallengeDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? description = null,Object? weekStart = null,Object? isAccepted = null,Object? isCompleted = null,Object? completedAt = freezed,Object? savingsAmountMinor = freezed,}) {
  return _then(_PennyChallengeDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,weekStart: null == weekStart ? _self.weekStart : weekStart // ignore: cast_nullable_to_non_nullable
as DateTime,isAccepted: null == isAccepted ? _self.isAccepted : isAccepted // ignore: cast_nullable_to_non_nullable
as bool,isCompleted: null == isCompleted ? _self.isCompleted : isCompleted // ignore: cast_nullable_to_non_nullable
as bool,completedAt: freezed == completedAt ? _self.completedAt : completedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,savingsAmountMinor: freezed == savingsAmountMinor ? _self.savingsAmountMinor : savingsAmountMinor // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
