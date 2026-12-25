// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'user_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$UserDto {

 String get id; String get email; String? get fullName; String? get phoneNumber; String? get photoUrl; String? get bio;/// What they said they earn a month, in paise. Null until onboarding
/// asks — which is different from zero, and the app shows it differently.
 int? get monthlyIncomeMinor; String? get currency; int get onyxPoints;/// Server-owned. The client never sends a point total: the server
/// decides the value and makes the challenge's state change in the same
/// database transaction (audit H9).
 UserPreferencesDto get preferences;
/// Create a copy of UserDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserDtoCopyWith<UserDto> get copyWith => _$UserDtoCopyWithImpl<UserDto>(this as UserDto, _$identity);

  /// Serializes this UserDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UserDto&&(identical(other.id, id) || other.id == id)&&(identical(other.email, email) || other.email == email)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.phoneNumber, phoneNumber) || other.phoneNumber == phoneNumber)&&(identical(other.photoUrl, photoUrl) || other.photoUrl == photoUrl)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.monthlyIncomeMinor, monthlyIncomeMinor) || other.monthlyIncomeMinor == monthlyIncomeMinor)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.onyxPoints, onyxPoints) || other.onyxPoints == onyxPoints)&&(identical(other.preferences, preferences) || other.preferences == preferences));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,email,fullName,phoneNumber,photoUrl,bio,monthlyIncomeMinor,currency,onyxPoints,preferences);

@override
String toString() {
  return 'UserDto(id: $id, email: $email, fullName: $fullName, phoneNumber: $phoneNumber, photoUrl: $photoUrl, bio: $bio, monthlyIncomeMinor: $monthlyIncomeMinor, currency: $currency, onyxPoints: $onyxPoints, preferences: $preferences)';
}


}

/// @nodoc
abstract mixin class $UserDtoCopyWith<$Res>  {
  factory $UserDtoCopyWith(UserDto value, $Res Function(UserDto) _then) = _$UserDtoCopyWithImpl;
@useResult
$Res call({
 String id, String email, String? fullName, String? phoneNumber, String? photoUrl, String? bio, int? monthlyIncomeMinor, String? currency, int onyxPoints, UserPreferencesDto preferences
});


$UserPreferencesDtoCopyWith<$Res> get preferences;

}
/// @nodoc
class _$UserDtoCopyWithImpl<$Res>
    implements $UserDtoCopyWith<$Res> {
  _$UserDtoCopyWithImpl(this._self, this._then);

  final UserDto _self;
  final $Res Function(UserDto) _then;

/// Create a copy of UserDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? email = null,Object? fullName = freezed,Object? phoneNumber = freezed,Object? photoUrl = freezed,Object? bio = freezed,Object? monthlyIncomeMinor = freezed,Object? currency = freezed,Object? onyxPoints = null,Object? preferences = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,email: null == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String,fullName: freezed == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String?,phoneNumber: freezed == phoneNumber ? _self.phoneNumber : phoneNumber // ignore: cast_nullable_to_non_nullable
as String?,photoUrl: freezed == photoUrl ? _self.photoUrl : photoUrl // ignore: cast_nullable_to_non_nullable
as String?,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,monthlyIncomeMinor: freezed == monthlyIncomeMinor ? _self.monthlyIncomeMinor : monthlyIncomeMinor // ignore: cast_nullable_to_non_nullable
as int?,currency: freezed == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String?,onyxPoints: null == onyxPoints ? _self.onyxPoints : onyxPoints // ignore: cast_nullable_to_non_nullable
as int,preferences: null == preferences ? _self.preferences : preferences // ignore: cast_nullable_to_non_nullable
as UserPreferencesDto,
  ));
}
/// Create a copy of UserDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserPreferencesDtoCopyWith<$Res> get preferences {
  
  return $UserPreferencesDtoCopyWith<$Res>(_self.preferences, (value) {
    return _then(_self.copyWith(preferences: value));
  });
}
}


/// Adds pattern-matching-related methods to [UserDto].
extension UserDtoPatterns on UserDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UserDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UserDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UserDto value)  $default,){
final _that = this;
switch (_that) {
case _UserDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UserDto value)?  $default,){
final _that = this;
switch (_that) {
case _UserDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String email,  String? fullName,  String? phoneNumber,  String? photoUrl,  String? bio,  int? monthlyIncomeMinor,  String? currency,  int onyxPoints,  UserPreferencesDto preferences)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UserDto() when $default != null:
return $default(_that.id,_that.email,_that.fullName,_that.phoneNumber,_that.photoUrl,_that.bio,_that.monthlyIncomeMinor,_that.currency,_that.onyxPoints,_that.preferences);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String email,  String? fullName,  String? phoneNumber,  String? photoUrl,  String? bio,  int? monthlyIncomeMinor,  String? currency,  int onyxPoints,  UserPreferencesDto preferences)  $default,) {final _that = this;
switch (_that) {
case _UserDto():
return $default(_that.id,_that.email,_that.fullName,_that.phoneNumber,_that.photoUrl,_that.bio,_that.monthlyIncomeMinor,_that.currency,_that.onyxPoints,_that.preferences);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String email,  String? fullName,  String? phoneNumber,  String? photoUrl,  String? bio,  int? monthlyIncomeMinor,  String? currency,  int onyxPoints,  UserPreferencesDto preferences)?  $default,) {final _that = this;
switch (_that) {
case _UserDto() when $default != null:
return $default(_that.id,_that.email,_that.fullName,_that.phoneNumber,_that.photoUrl,_that.bio,_that.monthlyIncomeMinor,_that.currency,_that.onyxPoints,_that.preferences);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _UserDto extends UserDto {
  const _UserDto({required this.id, required this.email, this.fullName, this.phoneNumber, this.photoUrl, this.bio, this.monthlyIncomeMinor, this.currency, this.onyxPoints = 0, this.preferences = const UserPreferencesDto()}): super._();
  factory _UserDto.fromJson(Map<String, dynamic> json) => _$UserDtoFromJson(json);

@override final  String id;
@override final  String email;
@override final  String? fullName;
@override final  String? phoneNumber;
@override final  String? photoUrl;
@override final  String? bio;
/// What they said they earn a month, in paise. Null until onboarding
/// asks — which is different from zero, and the app shows it differently.
@override final  int? monthlyIncomeMinor;
@override final  String? currency;
@override@JsonKey() final  int onyxPoints;
/// Server-owned. The client never sends a point total: the server
/// decides the value and makes the challenge's state change in the same
/// database transaction (audit H9).
@override@JsonKey() final  UserPreferencesDto preferences;

/// Create a copy of UserDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserDtoCopyWith<_UserDto> get copyWith => __$UserDtoCopyWithImpl<_UserDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UserDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _UserDto&&(identical(other.id, id) || other.id == id)&&(identical(other.email, email) || other.email == email)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.phoneNumber, phoneNumber) || other.phoneNumber == phoneNumber)&&(identical(other.photoUrl, photoUrl) || other.photoUrl == photoUrl)&&(identical(other.bio, bio) || other.bio == bio)&&(identical(other.monthlyIncomeMinor, monthlyIncomeMinor) || other.monthlyIncomeMinor == monthlyIncomeMinor)&&(identical(other.currency, currency) || other.currency == currency)&&(identical(other.onyxPoints, onyxPoints) || other.onyxPoints == onyxPoints)&&(identical(other.preferences, preferences) || other.preferences == preferences));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,email,fullName,phoneNumber,photoUrl,bio,monthlyIncomeMinor,currency,onyxPoints,preferences);

@override
String toString() {
  return 'UserDto(id: $id, email: $email, fullName: $fullName, phoneNumber: $phoneNumber, photoUrl: $photoUrl, bio: $bio, monthlyIncomeMinor: $monthlyIncomeMinor, currency: $currency, onyxPoints: $onyxPoints, preferences: $preferences)';
}


}

/// @nodoc
abstract mixin class _$UserDtoCopyWith<$Res> implements $UserDtoCopyWith<$Res> {
  factory _$UserDtoCopyWith(_UserDto value, $Res Function(_UserDto) _then) = __$UserDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String email, String? fullName, String? phoneNumber, String? photoUrl, String? bio, int? monthlyIncomeMinor, String? currency, int onyxPoints, UserPreferencesDto preferences
});


@override $UserPreferencesDtoCopyWith<$Res> get preferences;

}
/// @nodoc
class __$UserDtoCopyWithImpl<$Res>
    implements _$UserDtoCopyWith<$Res> {
  __$UserDtoCopyWithImpl(this._self, this._then);

  final _UserDto _self;
  final $Res Function(_UserDto) _then;

/// Create a copy of UserDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? email = null,Object? fullName = freezed,Object? phoneNumber = freezed,Object? photoUrl = freezed,Object? bio = freezed,Object? monthlyIncomeMinor = freezed,Object? currency = freezed,Object? onyxPoints = null,Object? preferences = null,}) {
  return _then(_UserDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,email: null == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String,fullName: freezed == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String?,phoneNumber: freezed == phoneNumber ? _self.phoneNumber : phoneNumber // ignore: cast_nullable_to_non_nullable
as String?,photoUrl: freezed == photoUrl ? _self.photoUrl : photoUrl // ignore: cast_nullable_to_non_nullable
as String?,bio: freezed == bio ? _self.bio : bio // ignore: cast_nullable_to_non_nullable
as String?,monthlyIncomeMinor: freezed == monthlyIncomeMinor ? _self.monthlyIncomeMinor : monthlyIncomeMinor // ignore: cast_nullable_to_non_nullable
as int?,currency: freezed == currency ? _self.currency : currency // ignore: cast_nullable_to_non_nullable
as String?,onyxPoints: null == onyxPoints ? _self.onyxPoints : onyxPoints // ignore: cast_nullable_to_non_nullable
as int,preferences: null == preferences ? _self.preferences : preferences // ignore: cast_nullable_to_non_nullable
as UserPreferencesDto,
  ));
}

/// Create a copy of UserDto
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$UserPreferencesDtoCopyWith<$Res> get preferences {
  
  return $UserPreferencesDtoCopyWith<$Res>(_self.preferences, (value) {
    return _then(_self.copyWith(preferences: value));
  });
}
}


/// @nodoc
mixin _$UserPreferencesDto {

 bool get autoScanReceipts; bool get pushNotifications; bool get emailReports;
/// Create a copy of UserPreferencesDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$UserPreferencesDtoCopyWith<UserPreferencesDto> get copyWith => _$UserPreferencesDtoCopyWithImpl<UserPreferencesDto>(this as UserPreferencesDto, _$identity);

  /// Serializes this UserPreferencesDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is UserPreferencesDto&&(identical(other.autoScanReceipts, autoScanReceipts) || other.autoScanReceipts == autoScanReceipts)&&(identical(other.pushNotifications, pushNotifications) || other.pushNotifications == pushNotifications)&&(identical(other.emailReports, emailReports) || other.emailReports == emailReports));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,autoScanReceipts,pushNotifications,emailReports);

@override
String toString() {
  return 'UserPreferencesDto(autoScanReceipts: $autoScanReceipts, pushNotifications: $pushNotifications, emailReports: $emailReports)';
}


}

/// @nodoc
abstract mixin class $UserPreferencesDtoCopyWith<$Res>  {
  factory $UserPreferencesDtoCopyWith(UserPreferencesDto value, $Res Function(UserPreferencesDto) _then) = _$UserPreferencesDtoCopyWithImpl;
@useResult
$Res call({
 bool autoScanReceipts, bool pushNotifications, bool emailReports
});




}
/// @nodoc
class _$UserPreferencesDtoCopyWithImpl<$Res>
    implements $UserPreferencesDtoCopyWith<$Res> {
  _$UserPreferencesDtoCopyWithImpl(this._self, this._then);

  final UserPreferencesDto _self;
  final $Res Function(UserPreferencesDto) _then;

/// Create a copy of UserPreferencesDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? autoScanReceipts = null,Object? pushNotifications = null,Object? emailReports = null,}) {
  return _then(_self.copyWith(
autoScanReceipts: null == autoScanReceipts ? _self.autoScanReceipts : autoScanReceipts // ignore: cast_nullable_to_non_nullable
as bool,pushNotifications: null == pushNotifications ? _self.pushNotifications : pushNotifications // ignore: cast_nullable_to_non_nullable
as bool,emailReports: null == emailReports ? _self.emailReports : emailReports // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [UserPreferencesDto].
extension UserPreferencesDtoPatterns on UserPreferencesDto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _UserPreferencesDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _UserPreferencesDto() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _UserPreferencesDto value)  $default,){
final _that = this;
switch (_that) {
case _UserPreferencesDto():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _UserPreferencesDto value)?  $default,){
final _that = this;
switch (_that) {
case _UserPreferencesDto() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool autoScanReceipts,  bool pushNotifications,  bool emailReports)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _UserPreferencesDto() when $default != null:
return $default(_that.autoScanReceipts,_that.pushNotifications,_that.emailReports);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool autoScanReceipts,  bool pushNotifications,  bool emailReports)  $default,) {final _that = this;
switch (_that) {
case _UserPreferencesDto():
return $default(_that.autoScanReceipts,_that.pushNotifications,_that.emailReports);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool autoScanReceipts,  bool pushNotifications,  bool emailReports)?  $default,) {final _that = this;
switch (_that) {
case _UserPreferencesDto() when $default != null:
return $default(_that.autoScanReceipts,_that.pushNotifications,_that.emailReports);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _UserPreferencesDto extends UserPreferencesDto {
  const _UserPreferencesDto({this.autoScanReceipts = true, this.pushNotifications = true, this.emailReports = false}): super._();
  factory _UserPreferencesDto.fromJson(Map<String, dynamic> json) => _$UserPreferencesDtoFromJson(json);

@override@JsonKey() final  bool autoScanReceipts;
@override@JsonKey() final  bool pushNotifications;
@override@JsonKey() final  bool emailReports;

/// Create a copy of UserPreferencesDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$UserPreferencesDtoCopyWith<_UserPreferencesDto> get copyWith => __$UserPreferencesDtoCopyWithImpl<_UserPreferencesDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$UserPreferencesDtoToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _UserPreferencesDto&&(identical(other.autoScanReceipts, autoScanReceipts) || other.autoScanReceipts == autoScanReceipts)&&(identical(other.pushNotifications, pushNotifications) || other.pushNotifications == pushNotifications)&&(identical(other.emailReports, emailReports) || other.emailReports == emailReports));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,autoScanReceipts,pushNotifications,emailReports);

@override
String toString() {
  return 'UserPreferencesDto(autoScanReceipts: $autoScanReceipts, pushNotifications: $pushNotifications, emailReports: $emailReports)';
}


}

/// @nodoc
abstract mixin class _$UserPreferencesDtoCopyWith<$Res> implements $UserPreferencesDtoCopyWith<$Res> {
  factory _$UserPreferencesDtoCopyWith(_UserPreferencesDto value, $Res Function(_UserPreferencesDto) _then) = __$UserPreferencesDtoCopyWithImpl;
@override @useResult
$Res call({
 bool autoScanReceipts, bool pushNotifications, bool emailReports
});




}
/// @nodoc
class __$UserPreferencesDtoCopyWithImpl<$Res>
    implements _$UserPreferencesDtoCopyWith<$Res> {
  __$UserPreferencesDtoCopyWithImpl(this._self, this._then);

  final _UserPreferencesDto _self;
  final $Res Function(_UserPreferencesDto) _then;

/// Create a copy of UserPreferencesDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? autoScanReceipts = null,Object? pushNotifications = null,Object? emailReports = null,}) {
  return _then(_UserPreferencesDto(
autoScanReceipts: null == autoScanReceipts ? _self.autoScanReceipts : autoScanReceipts // ignore: cast_nullable_to_non_nullable
as bool,pushNotifications: null == pushNotifications ? _self.pushNotifications : pushNotifications // ignore: cast_nullable_to_non_nullable
as bool,emailReports: null == emailReports ? _self.emailReports : emailReports // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
