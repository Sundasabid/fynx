// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'transaction_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$TransactionDto {

 String get id; String get merchant; String get category;/// Paise. Never a decimal, on the wire or in the database
/// (BACKEND_CONTRACT.md §1.5).
 int get amountMinor;/// UTC, ISO-8601 with `Z`. Converted to local time for display only.
 DateTime get dateTime; String get paymentMethod;@JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson) TransactionSource get source; bool get isIncome; String? get receiptId; String? get smsRecordId; String? get voiceRecordId;
/// Create a copy of TransactionDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TransactionDtoCopyWith<TransactionDto> get copyWith => _$TransactionDtoCopyWithImpl<TransactionDto>(this as TransactionDto, _$identity);

  /// Serializes this TransactionDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TransactionDto&&(identical(other.id, id) || other.id == id)&&(identical(other.merchant, merchant) || other.merchant == merchant)&&(identical(other.category, category) || other.category == category)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime)&&(identical(other.paymentMethod, paymentMethod) || other.paymentMethod == paymentMethod)&&(identical(other.source, source) || other.source == source)&&(identical(other.isIncome, isIncome) || other.isIncome == isIncome)&&(identical(other.receiptId, receiptId) || other.receiptId == receiptId)&&(identical(other.smsRecordId, smsRecordId) || other.smsRecordId == smsRecordId)&&(identical(other.voiceRecordId, voiceRecordId) || other.voiceRecordId == voiceRecordId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,merchant,category,amountMinor,dateTime,paymentMethod,source,isIncome,receiptId,smsRecordId,voiceRecordId);

@override
String toString() {
  return 'TransactionDto(id: $id, merchant: $merchant, category: $category, amountMinor: $amountMinor, dateTime: $dateTime, paymentMethod: $paymentMethod, source: $source, isIncome: $isIncome, receiptId: $receiptId, smsRecordId: $smsRecordId, voiceRecordId: $voiceRecordId)';
}


}

/// @nodoc
abstract mixin class $TransactionDtoCopyWith<$Res>  {
  factory $TransactionDtoCopyWith(TransactionDto value, $Res Function(TransactionDto) _then) = _$TransactionDtoCopyWithImpl;
@useResult
$Res call({
 String id, String merchant, String category, int amountMinor, DateTime dateTime, String paymentMethod,@JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson) TransactionSource source, bool isIncome, String? receiptId, String? smsRecordId, String? voiceRecordId
});




}
/// @nodoc
class _$TransactionDtoCopyWithImpl<$Res>
    implements $TransactionDtoCopyWith<$Res> {
  _$TransactionDtoCopyWithImpl(this._self, this._then);

  final TransactionDto _self;
  final $Res Function(TransactionDto) _then;

/// Create a copy of TransactionDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? merchant = null,Object? category = null,Object? amountMinor = null,Object? dateTime = null,Object? paymentMethod = null,Object? source = null,Object? isIncome = null,Object? receiptId = freezed,Object? smsRecordId = freezed,Object? voiceRecordId = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,merchant: null == merchant ? _self.merchant : merchant // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,paymentMethod: null == paymentMethod ? _self.paymentMethod : paymentMethod // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as TransactionSource,isIncome: null == isIncome ? _self.isIncome : isIncome // ignore: cast_nullable_to_non_nullable
as bool,receiptId: freezed == receiptId ? _self.receiptId : receiptId // ignore: cast_nullable_to_non_nullable
as String?,smsRecordId: freezed == smsRecordId ? _self.smsRecordId : smsRecordId // ignore: cast_nullable_to_non_nullable
as String?,voiceRecordId: freezed == voiceRecordId ? _self.voiceRecordId : voiceRecordId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [TransactionDto].
extension TransactionDtoPatterns on TransactionDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TransactionDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TransactionDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TransactionDto value)  $default,){
final _that = this;
switch (_that) {
case _TransactionDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TransactionDto value)?  $default,){
final _that = this;
switch (_that) {
case _TransactionDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String merchant,  String category,  int amountMinor,  DateTime dateTime,  String paymentMethod, @JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson)  TransactionSource source,  bool isIncome,  String? receiptId,  String? smsRecordId,  String? voiceRecordId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TransactionDto() when $default != null:
return $default(_that.id,_that.merchant,_that.category,_that.amountMinor,_that.dateTime,_that.paymentMethod,_that.source,_that.isIncome,_that.receiptId,_that.smsRecordId,_that.voiceRecordId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String merchant,  String category,  int amountMinor,  DateTime dateTime,  String paymentMethod, @JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson)  TransactionSource source,  bool isIncome,  String? receiptId,  String? smsRecordId,  String? voiceRecordId)  $default,) {final _that = this;
switch (_that) {
case _TransactionDto():
return $default(_that.id,_that.merchant,_that.category,_that.amountMinor,_that.dateTime,_that.paymentMethod,_that.source,_that.isIncome,_that.receiptId,_that.smsRecordId,_that.voiceRecordId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String merchant,  String category,  int amountMinor,  DateTime dateTime,  String paymentMethod, @JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson)  TransactionSource source,  bool isIncome,  String? receiptId,  String? smsRecordId,  String? voiceRecordId)?  $default,) {final _that = this;
switch (_that) {
case _TransactionDto() when $default != null:
return $default(_that.id,_that.merchant,_that.category,_that.amountMinor,_that.dateTime,_that.paymentMethod,_that.source,_that.isIncome,_that.receiptId,_that.smsRecordId,_that.voiceRecordId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TransactionDto extends TransactionDto {
  const _TransactionDto({required this.id, required this.merchant, required this.category, required this.amountMinor, required this.dateTime, required this.paymentMethod, @JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson) required this.source, required this.isIncome, this.receiptId, this.smsRecordId, this.voiceRecordId}): super._();
  factory _TransactionDto.fromJson(Map<String, dynamic> json) => _$TransactionDtoFromJson(json);

@override final  String id;
@override final  String merchant;
@override final  String category;
/// Paise. Never a decimal, on the wire or in the database
/// (BACKEND_CONTRACT.md §1.5).
@override final  int amountMinor;
/// UTC, ISO-8601 with `Z`. Converted to local time for display only.
@override final  DateTime dateTime;
@override final  String paymentMethod;
@override@JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson) final  TransactionSource source;
@override final  bool isIncome;
@override final  String? receiptId;
@override final  String? smsRecordId;
@override final  String? voiceRecordId;

/// Create a copy of TransactionDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TransactionDtoCopyWith<_TransactionDto> get copyWith => __$TransactionDtoCopyWithImpl<_TransactionDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TransactionDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _TransactionDto&&(identical(other.id, id) || other.id == id)&&(identical(other.merchant, merchant) || other.merchant == merchant)&&(identical(other.category, category) || other.category == category)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime)&&(identical(other.paymentMethod, paymentMethod) || other.paymentMethod == paymentMethod)&&(identical(other.source, source) || other.source == source)&&(identical(other.isIncome, isIncome) || other.isIncome == isIncome)&&(identical(other.receiptId, receiptId) || other.receiptId == receiptId)&&(identical(other.smsRecordId, smsRecordId) || other.smsRecordId == smsRecordId)&&(identical(other.voiceRecordId, voiceRecordId) || other.voiceRecordId == voiceRecordId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,merchant,category,amountMinor,dateTime,paymentMethod,source,isIncome,receiptId,smsRecordId,voiceRecordId);

@override
String toString() {
  return 'TransactionDto(id: $id, merchant: $merchant, category: $category, amountMinor: $amountMinor, dateTime: $dateTime, paymentMethod: $paymentMethod, source: $source, isIncome: $isIncome, receiptId: $receiptId, smsRecordId: $smsRecordId, voiceRecordId: $voiceRecordId)';
}


}

/// @nodoc
abstract mixin class _$TransactionDtoCopyWith<$Res> implements $TransactionDtoCopyWith<$Res> {
  factory _$TransactionDtoCopyWith(_TransactionDto value, $Res Function(_TransactionDto) _then) = __$TransactionDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String merchant, String category, int amountMinor, DateTime dateTime, String paymentMethod,@JsonKey(fromJson: _sourceFromJson, toJson: _sourceToJson) TransactionSource source, bool isIncome, String? receiptId, String? smsRecordId, String? voiceRecordId
});




}
/// @nodoc
class __$TransactionDtoCopyWithImpl<$Res>
    implements _$TransactionDtoCopyWith<$Res> {
  __$TransactionDtoCopyWithImpl(this._self, this._then);

  final _TransactionDto _self;
  final $Res Function(_TransactionDto) _then;

/// Create a copy of TransactionDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? merchant = null,Object? category = null,Object? amountMinor = null,Object? dateTime = null,Object? paymentMethod = null,Object? source = null,Object? isIncome = null,Object? receiptId = freezed,Object? smsRecordId = freezed,Object? voiceRecordId = freezed,}) {
  return _then(_TransactionDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,merchant: null == merchant ? _self.merchant : merchant // ignore: cast_nullable_to_non_nullable
as String,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,paymentMethod: null == paymentMethod ? _self.paymentMethod : paymentMethod // ignore: cast_nullable_to_non_nullable
as String,source: null == source ? _self.source : source // ignore: cast_nullable_to_non_nullable
as TransactionSource,isIncome: null == isIncome ? _self.isIncome : isIncome // ignore: cast_nullable_to_non_nullable
as bool,receiptId: freezed == receiptId ? _self.receiptId : receiptId // ignore: cast_nullable_to_non_nullable
as String?,smsRecordId: freezed == smsRecordId ? _self.smsRecordId : smsRecordId // ignore: cast_nullable_to_non_nullable
as String?,voiceRecordId: freezed == voiceRecordId ? _self.voiceRecordId : voiceRecordId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
