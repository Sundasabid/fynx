// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'debt_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$DebtDto {

 String get id; String get personName; String? get phoneNumber;/// What is owed, in paise.
 int get amountMinor;/// UTC: when it was lent or borrowed.
 DateTime get dateTime;@JsonKey(fromJson: _typeFromJson, toJson: _typeToJson) DebtType get type; bool get isSettled;
/// Create a copy of DebtDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$DebtDtoCopyWith<DebtDto> get copyWith => _$DebtDtoCopyWithImpl<DebtDto>(this as DebtDto, _$identity);

  /// Serializes this DebtDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is DebtDto&&(identical(other.id, id) || other.id == id)&&(identical(other.personName, personName) || other.personName == personName)&&(identical(other.phoneNumber, phoneNumber) || other.phoneNumber == phoneNumber)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime)&&(identical(other.type, type) || other.type == type)&&(identical(other.isSettled, isSettled) || other.isSettled == isSettled));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,personName,phoneNumber,amountMinor,dateTime,type,isSettled);

@override
String toString() {
  return 'DebtDto(id: $id, personName: $personName, phoneNumber: $phoneNumber, amountMinor: $amountMinor, dateTime: $dateTime, type: $type, isSettled: $isSettled)';
}


}

/// @nodoc
abstract mixin class $DebtDtoCopyWith<$Res>  {
  factory $DebtDtoCopyWith(DebtDto value, $Res Function(DebtDto) _then) = _$DebtDtoCopyWithImpl;
@useResult
$Res call({
 String id, String personName, String? phoneNumber, int amountMinor, DateTime dateTime,@JsonKey(fromJson: _typeFromJson, toJson: _typeToJson) DebtType type, bool isSettled
});




}
/// @nodoc
class _$DebtDtoCopyWithImpl<$Res>
    implements $DebtDtoCopyWith<$Res> {
  _$DebtDtoCopyWithImpl(this._self, this._then);

  final DebtDto _self;
  final $Res Function(DebtDto) _then;

/// Create a copy of DebtDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? personName = null,Object? phoneNumber = freezed,Object? amountMinor = null,Object? dateTime = null,Object? type = null,Object? isSettled = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,personName: null == personName ? _self.personName : personName // ignore: cast_nullable_to_non_nullable
as String,phoneNumber: freezed == phoneNumber ? _self.phoneNumber : phoneNumber // ignore: cast_nullable_to_non_nullable
as String?,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as DebtType,isSettled: null == isSettled ? _self.isSettled : isSettled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [DebtDto].
extension DebtDtoPatterns on DebtDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _DebtDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _DebtDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _DebtDto value)  $default,){
final _that = this;
switch (_that) {
case _DebtDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _DebtDto value)?  $default,){
final _that = this;
switch (_that) {
case _DebtDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String personName,  String? phoneNumber,  int amountMinor,  DateTime dateTime, @JsonKey(fromJson: _typeFromJson, toJson: _typeToJson)  DebtType type,  bool isSettled)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _DebtDto() when $default != null:
return $default(_that.id,_that.personName,_that.phoneNumber,_that.amountMinor,_that.dateTime,_that.type,_that.isSettled);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String personName,  String? phoneNumber,  int amountMinor,  DateTime dateTime, @JsonKey(fromJson: _typeFromJson, toJson: _typeToJson)  DebtType type,  bool isSettled)  $default,) {final _that = this;
switch (_that) {
case _DebtDto():
return $default(_that.id,_that.personName,_that.phoneNumber,_that.amountMinor,_that.dateTime,_that.type,_that.isSettled);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String personName,  String? phoneNumber,  int amountMinor,  DateTime dateTime, @JsonKey(fromJson: _typeFromJson, toJson: _typeToJson)  DebtType type,  bool isSettled)?  $default,) {final _that = this;
switch (_that) {
case _DebtDto() when $default != null:
return $default(_that.id,_that.personName,_that.phoneNumber,_that.amountMinor,_that.dateTime,_that.type,_that.isSettled);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _DebtDto extends DebtDto {
  const _DebtDto({required this.id, required this.personName, this.phoneNumber, required this.amountMinor, required this.dateTime, @JsonKey(fromJson: _typeFromJson, toJson: _typeToJson) required this.type, this.isSettled = false}): super._();
  factory _DebtDto.fromJson(Map<String, dynamic> json) => _$DebtDtoFromJson(json);

@override final  String id;
@override final  String personName;
@override final  String? phoneNumber;
/// What is owed, in paise.
@override final  int amountMinor;
/// UTC: when it was lent or borrowed.
@override final  DateTime dateTime;
@override@JsonKey(fromJson: _typeFromJson, toJson: _typeToJson) final  DebtType type;
@override@JsonKey() final  bool isSettled;

/// Create a copy of DebtDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$DebtDtoCopyWith<_DebtDto> get copyWith => __$DebtDtoCopyWithImpl<_DebtDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$DebtDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _DebtDto&&(identical(other.id, id) || other.id == id)&&(identical(other.personName, personName) || other.personName == personName)&&(identical(other.phoneNumber, phoneNumber) || other.phoneNumber == phoneNumber)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime)&&(identical(other.type, type) || other.type == type)&&(identical(other.isSettled, isSettled) || other.isSettled == isSettled));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,personName,phoneNumber,amountMinor,dateTime,type,isSettled);

@override
String toString() {
  return 'DebtDto(id: $id, personName: $personName, phoneNumber: $phoneNumber, amountMinor: $amountMinor, dateTime: $dateTime, type: $type, isSettled: $isSettled)';
}


}

/// @nodoc
abstract mixin class _$DebtDtoCopyWith<$Res> implements $DebtDtoCopyWith<$Res> {
  factory _$DebtDtoCopyWith(_DebtDto value, $Res Function(_DebtDto) _then) = __$DebtDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String personName, String? phoneNumber, int amountMinor, DateTime dateTime,@JsonKey(fromJson: _typeFromJson, toJson: _typeToJson) DebtType type, bool isSettled
});




}
/// @nodoc
class __$DebtDtoCopyWithImpl<$Res>
    implements _$DebtDtoCopyWith<$Res> {
  __$DebtDtoCopyWithImpl(this._self, this._then);

  final _DebtDto _self;
  final $Res Function(_DebtDto) _then;

/// Create a copy of DebtDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? personName = null,Object? phoneNumber = freezed,Object? amountMinor = null,Object? dateTime = null,Object? type = null,Object? isSettled = null,}) {
  return _then(_DebtDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,personName: null == personName ? _self.personName : personName // ignore: cast_nullable_to_non_nullable
as String,phoneNumber: freezed == phoneNumber ? _self.phoneNumber : phoneNumber // ignore: cast_nullable_to_non_nullable
as String?,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as DebtType,isSettled: null == isSettled ? _self.isSettled : isSettled // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
