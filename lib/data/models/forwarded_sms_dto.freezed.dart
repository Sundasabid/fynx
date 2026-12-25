// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'forwarded_sms_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ForwardedSmsDto {

 String get id; String get rawText;@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) ForwardedSmsStatus get status; String? get merchantName;/// Paise. Null when the parse found no amount, which is different from
/// an amount of zero.
 int? get amountMinor; String? get category; bool? get isIncome;/// UTC: when the message arrived.
 DateTime get dateTime;/// The transaction this message became, once one was created from it.
 String? get transactionId;
/// Create a copy of ForwardedSmsDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ForwardedSmsDtoCopyWith<ForwardedSmsDto> get copyWith => _$ForwardedSmsDtoCopyWithImpl<ForwardedSmsDto>(this as ForwardedSmsDto, _$identity);

  /// Serializes this ForwardedSmsDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ForwardedSmsDto&&(identical(other.id, id) || other.id == id)&&(identical(other.rawText, rawText) || other.rawText == rawText)&&(identical(other.status, status) || other.status == status)&&(identical(other.merchantName, merchantName) || other.merchantName == merchantName)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.category, category) || other.category == category)&&(identical(other.isIncome, isIncome) || other.isIncome == isIncome)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime)&&(identical(other.transactionId, transactionId) || other.transactionId == transactionId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,rawText,status,merchantName,amountMinor,category,isIncome,dateTime,transactionId);

@override
String toString() {
  return 'ForwardedSmsDto(id: $id, rawText: $rawText, status: $status, merchantName: $merchantName, amountMinor: $amountMinor, category: $category, isIncome: $isIncome, dateTime: $dateTime, transactionId: $transactionId)';
}


}

/// @nodoc
abstract mixin class $ForwardedSmsDtoCopyWith<$Res>  {
  factory $ForwardedSmsDtoCopyWith(ForwardedSmsDto value, $Res Function(ForwardedSmsDto) _then) = _$ForwardedSmsDtoCopyWithImpl;
@useResult
$Res call({
 String id, String rawText,@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) ForwardedSmsStatus status, String? merchantName, int? amountMinor, String? category, bool? isIncome, DateTime dateTime, String? transactionId
});




}
/// @nodoc
class _$ForwardedSmsDtoCopyWithImpl<$Res>
    implements $ForwardedSmsDtoCopyWith<$Res> {
  _$ForwardedSmsDtoCopyWithImpl(this._self, this._then);

  final ForwardedSmsDto _self;
  final $Res Function(ForwardedSmsDto) _then;

/// Create a copy of ForwardedSmsDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? rawText = null,Object? status = null,Object? merchantName = freezed,Object? amountMinor = freezed,Object? category = freezed,Object? isIncome = freezed,Object? dateTime = null,Object? transactionId = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,rawText: null == rawText ? _self.rawText : rawText // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ForwardedSmsStatus,merchantName: freezed == merchantName ? _self.merchantName : merchantName // ignore: cast_nullable_to_non_nullable
as String?,amountMinor: freezed == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String?,isIncome: freezed == isIncome ? _self.isIncome : isIncome // ignore: cast_nullable_to_non_nullable
as bool?,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,transactionId: freezed == transactionId ? _self.transactionId : transactionId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ForwardedSmsDto].
extension ForwardedSmsDtoPatterns on ForwardedSmsDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ForwardedSmsDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ForwardedSmsDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ForwardedSmsDto value)  $default,){
final _that = this;
switch (_that) {
case _ForwardedSmsDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ForwardedSmsDto value)?  $default,){
final _that = this;
switch (_that) {
case _ForwardedSmsDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String rawText, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  ForwardedSmsStatus status,  String? merchantName,  int? amountMinor,  String? category,  bool? isIncome,  DateTime dateTime,  String? transactionId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ForwardedSmsDto() when $default != null:
return $default(_that.id,_that.rawText,_that.status,_that.merchantName,_that.amountMinor,_that.category,_that.isIncome,_that.dateTime,_that.transactionId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String rawText, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  ForwardedSmsStatus status,  String? merchantName,  int? amountMinor,  String? category,  bool? isIncome,  DateTime dateTime,  String? transactionId)  $default,) {final _that = this;
switch (_that) {
case _ForwardedSmsDto():
return $default(_that.id,_that.rawText,_that.status,_that.merchantName,_that.amountMinor,_that.category,_that.isIncome,_that.dateTime,_that.transactionId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String rawText, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)  ForwardedSmsStatus status,  String? merchantName,  int? amountMinor,  String? category,  bool? isIncome,  DateTime dateTime,  String? transactionId)?  $default,) {final _that = this;
switch (_that) {
case _ForwardedSmsDto() when $default != null:
return $default(_that.id,_that.rawText,_that.status,_that.merchantName,_that.amountMinor,_that.category,_that.isIncome,_that.dateTime,_that.transactionId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ForwardedSmsDto extends ForwardedSmsDto {
  const _ForwardedSmsDto({required this.id, required this.rawText, @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) required this.status, this.merchantName, this.amountMinor, this.category, this.isIncome, required this.dateTime, this.transactionId}): super._();
  factory _ForwardedSmsDto.fromJson(Map<String, dynamic> json) => _$ForwardedSmsDtoFromJson(json);

@override final  String id;
@override final  String rawText;
@override@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) final  ForwardedSmsStatus status;
@override final  String? merchantName;
/// Paise. Null when the parse found no amount, which is different from
/// an amount of zero.
@override final  int? amountMinor;
@override final  String? category;
@override final  bool? isIncome;
/// UTC: when the message arrived.
@override final  DateTime dateTime;
/// The transaction this message became, once one was created from it.
@override final  String? transactionId;

/// Create a copy of ForwardedSmsDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ForwardedSmsDtoCopyWith<_ForwardedSmsDto> get copyWith => __$ForwardedSmsDtoCopyWithImpl<_ForwardedSmsDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ForwardedSmsDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ForwardedSmsDto&&(identical(other.id, id) || other.id == id)&&(identical(other.rawText, rawText) || other.rawText == rawText)&&(identical(other.status, status) || other.status == status)&&(identical(other.merchantName, merchantName) || other.merchantName == merchantName)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.category, category) || other.category == category)&&(identical(other.isIncome, isIncome) || other.isIncome == isIncome)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime)&&(identical(other.transactionId, transactionId) || other.transactionId == transactionId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,rawText,status,merchantName,amountMinor,category,isIncome,dateTime,transactionId);

@override
String toString() {
  return 'ForwardedSmsDto(id: $id, rawText: $rawText, status: $status, merchantName: $merchantName, amountMinor: $amountMinor, category: $category, isIncome: $isIncome, dateTime: $dateTime, transactionId: $transactionId)';
}


}

/// @nodoc
abstract mixin class _$ForwardedSmsDtoCopyWith<$Res> implements $ForwardedSmsDtoCopyWith<$Res> {
  factory _$ForwardedSmsDtoCopyWith(_ForwardedSmsDto value, $Res Function(_ForwardedSmsDto) _then) = __$ForwardedSmsDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String rawText,@JsonKey(fromJson: _statusFromJson, toJson: _statusToJson) ForwardedSmsStatus status, String? merchantName, int? amountMinor, String? category, bool? isIncome, DateTime dateTime, String? transactionId
});




}
/// @nodoc
class __$ForwardedSmsDtoCopyWithImpl<$Res>
    implements _$ForwardedSmsDtoCopyWith<$Res> {
  __$ForwardedSmsDtoCopyWithImpl(this._self, this._then);

  final _ForwardedSmsDto _self;
  final $Res Function(_ForwardedSmsDto) _then;

/// Create a copy of ForwardedSmsDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? rawText = null,Object? status = null,Object? merchantName = freezed,Object? amountMinor = freezed,Object? category = freezed,Object? isIncome = freezed,Object? dateTime = null,Object? transactionId = freezed,}) {
  return _then(_ForwardedSmsDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,rawText: null == rawText ? _self.rawText : rawText // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as ForwardedSmsStatus,merchantName: freezed == merchantName ? _self.merchantName : merchantName // ignore: cast_nullable_to_non_nullable
as String?,amountMinor: freezed == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int?,category: freezed == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String?,isIncome: freezed == isIncome ? _self.isIncome : isIncome // ignore: cast_nullable_to_non_nullable
as bool?,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,transactionId: freezed == transactionId ? _self.transactionId : transactionId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
