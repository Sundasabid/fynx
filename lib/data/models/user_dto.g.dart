// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_UserDto _$UserDtoFromJson(Map<String, dynamic> json) => _UserDto(
  id: json['id'] as String,
  email: json['email'] as String,
  fullName: json['fullName'] as String?,
  phoneNumber: json['phoneNumber'] as String?,
  photoUrl: json['photoUrl'] as String?,
  bio: json['bio'] as String?,
  monthlyIncomeMinor: (json['monthlyIncomeMinor'] as num?)?.toInt(),
  currency: json['currency'] as String?,
  onyxPoints: (json['onyxPoints'] as num?)?.toInt() ?? 0,
  preferences: json['preferences'] == null
      ? const UserPreferencesDto()
      : UserPreferencesDto.fromJson(
          json['preferences'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$UserDtoToJson(_UserDto instance) => <String, dynamic>{
  'id': instance.id,
  'email': instance.email,
  'fullName': instance.fullName,
  'phoneNumber': instance.phoneNumber,
  'photoUrl': instance.photoUrl,
  'bio': instance.bio,
  'monthlyIncomeMinor': instance.monthlyIncomeMinor,
  'currency': instance.currency,
  'onyxPoints': instance.onyxPoints,
  'preferences': instance.preferences,
};

_UserPreferencesDto _$UserPreferencesDtoFromJson(Map<String, dynamic> json) =>
    _UserPreferencesDto(
      autoScanReceipts: json['autoScanReceipts'] as bool? ?? true,
      pushNotifications: json['pushNotifications'] as bool? ?? true,
      emailReports: json['emailReports'] as bool? ?? false,
    );

Map<String, dynamic> _$UserPreferencesDtoToJson(_UserPreferencesDto instance) =>
    <String, dynamic>{
      'autoScanReceipts': instance.autoScanReceipts,
      'pushNotifications': instance.pushNotifications,
      'emailReports': instance.emailReports,
    };
