// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'receipt_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ReceiptDto {

 String get id;/// Where the image lives.
///
/// Today this is still a device-local file path, which is audit H10: a
/// reinstall, a cache clear or a new phone leaves the row pointing at
/// nothing. It becomes a durable URL once `POST /receipts/images`
/// exists on the backend; the field does not change shape when it does.
 String get imagePath; String get merchantName;/// The receipt total, in paise.
 int get amountMinor; String get category;/// UTC: the date on the receipt, not when it was scanned.
 DateTime get dateTime;
/// Create a copy of ReceiptDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ReceiptDtoCopyWith<ReceiptDto> get copyWith => _$ReceiptDtoCopyWithImpl<ReceiptDto>(this as ReceiptDto, _$identity);

  /// Serializes this ReceiptDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ReceiptDto&&(identical(other.id, id) || other.id == id)&&(identical(other.imagePath, imagePath) || other.imagePath == imagePath)&&(identical(other.merchantName, merchantName) || other.merchantName == merchantName)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.category, category) || other.category == category)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,imagePath,merchantName,amountMinor,category,dateTime);

@override
String toString() {
  return 'ReceiptDto(id: $id, imagePath: $imagePath, merchantName: $merchantName, amountMinor: $amountMinor, category: $category, dateTime: $dateTime)';
}


}

/// @nodoc
abstract mixin class $ReceiptDtoCopyWith<$Res>  {
  factory $ReceiptDtoCopyWith(ReceiptDto value, $Res Function(ReceiptDto) _then) = _$ReceiptDtoCopyWithImpl;
@useResult
$Res call({
 String id, String imagePath, String merchantName, int amountMinor, String category, DateTime dateTime
});




}
/// @nodoc
class _$ReceiptDtoCopyWithImpl<$Res>
    implements $ReceiptDtoCopyWith<$Res> {
  _$ReceiptDtoCopyWithImpl(this._self, this._then);

  final ReceiptDto _self;
  final $Res Function(ReceiptDto) _then;

/// Create a copy of ReceiptDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? imagePath = null,Object? merchantName = null,Object? amountMinor = null,Object? category = null,Object? dateTime = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,imagePath: null == imagePath ? _self.imagePath : imagePath // ignore: cast_nullable_to_non_nullable
as String,merchantName: null == merchantName ? _self.merchantName : merchantName // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}

}


/// Adds pattern-matching-related methods to [ReceiptDto].
extension ReceiptDtoPatterns on ReceiptDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ReceiptDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ReceiptDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ReceiptDto value)  $default,){
final _that = this;
switch (_that) {
case _ReceiptDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ReceiptDto value)?  $default,){
final _that = this;
switch (_that) {
case _ReceiptDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String imagePath,  String merchantName,  int amountMinor,  String category,  DateTime dateTime)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ReceiptDto() when $default != null:
return $default(_that.id,_that.imagePath,_that.merchantName,_that.amountMinor,_that.category,_that.dateTime);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String imagePath,  String merchantName,  int amountMinor,  String category,  DateTime dateTime)  $default,) {final _that = this;
switch (_that) {
case _ReceiptDto():
return $default(_that.id,_that.imagePath,_that.merchantName,_that.amountMinor,_that.category,_that.dateTime);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String imagePath,  String merchantName,  int amountMinor,  String category,  DateTime dateTime)?  $default,) {final _that = this;
switch (_that) {
case _ReceiptDto() when $default != null:
return $default(_that.id,_that.imagePath,_that.merchantName,_that.amountMinor,_that.category,_that.dateTime);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ReceiptDto extends ReceiptDto {
  const _ReceiptDto({required this.id, required this.imagePath, required this.merchantName, required this.amountMinor, required this.category, required this.dateTime}): super._();
  factory _ReceiptDto.fromJson(Map<String, dynamic> json) => _$ReceiptDtoFromJson(json);

@override final  String id;
/// Where the image lives.
///
/// Today this is still a device-local file path, which is audit H10: a
/// reinstall, a cache clear or a new phone leaves the row pointing at
/// nothing. It becomes a durable URL once `POST /receipts/images`
/// exists on the backend; the field does not change shape when it does.
@override final  String imagePath;
@override final  String merchantName;
/// The receipt total, in paise.
@override final  int amountMinor;
@override final  String category;
/// UTC: the date on the receipt, not when it was scanned.
@override final  DateTime dateTime;

/// Create a copy of ReceiptDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ReceiptDtoCopyWith<_ReceiptDto> get copyWith => __$ReceiptDtoCopyWithImpl<_ReceiptDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ReceiptDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ReceiptDto&&(identical(other.id, id) || other.id == id)&&(identical(other.imagePath, imagePath) || other.imagePath == imagePath)&&(identical(other.merchantName, merchantName) || other.merchantName == merchantName)&&(identical(other.amountMinor, amountMinor) || other.amountMinor == amountMinor)&&(identical(other.category, category) || other.category == category)&&(identical(other.dateTime, dateTime) || other.dateTime == dateTime));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,imagePath,merchantName,amountMinor,category,dateTime);

@override
String toString() {
  return 'ReceiptDto(id: $id, imagePath: $imagePath, merchantName: $merchantName, amountMinor: $amountMinor, category: $category, dateTime: $dateTime)';
}


}

/// @nodoc
abstract mixin class _$ReceiptDtoCopyWith<$Res> implements $ReceiptDtoCopyWith<$Res> {
  factory _$ReceiptDtoCopyWith(_ReceiptDto value, $Res Function(_ReceiptDto) _then) = __$ReceiptDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String imagePath, String merchantName, int amountMinor, String category, DateTime dateTime
});




}
/// @nodoc
class __$ReceiptDtoCopyWithImpl<$Res>
    implements _$ReceiptDtoCopyWith<$Res> {
  __$ReceiptDtoCopyWithImpl(this._self, this._then);

  final _ReceiptDto _self;
  final $Res Function(_ReceiptDto) _then;

/// Create a copy of ReceiptDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? imagePath = null,Object? merchantName = null,Object? amountMinor = null,Object? category = null,Object? dateTime = null,}) {
  return _then(_ReceiptDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,imagePath: null == imagePath ? _self.imagePath : imagePath // ignore: cast_nullable_to_non_nullable
as String,merchantName: null == merchantName ? _self.merchantName : merchantName // ignore: cast_nullable_to_non_nullable
as String,amountMinor: null == amountMinor ? _self.amountMinor : amountMinor // ignore: cast_nullable_to_non_nullable
as int,category: null == category ? _self.category : category // ignore: cast_nullable_to_non_nullable
as String,dateTime: null == dateTime ? _self.dateTime : dateTime // ignore: cast_nullable_to_non_nullable
as DateTime,
  ));
}


}

// dart format on
